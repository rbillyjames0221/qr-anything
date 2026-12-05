import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:file_picker/file_picker.dart';
import 'package:printing/printing.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:local_auth/local_auth.dart';
import 'payloads.dart';
import 'store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QrAnything());
}

const accent=Color(0xff315cd5);
Future<bool> authenticateDevice()async{
  try{
    final auth=LocalAuthentication();
    if(!await auth.isDeviceSupported())return false;
    return await auth.authenticate(localizedReason:'Unlock QR Anything',options:const AuthenticationOptions(stickyAuth:true));
  }catch(_){return false;}
}
class QrAnything extends StatefulWidget {
  const QrAnything({super.key});
  @override State<QrAnything> createState()=>_QrAnythingState();
}
class _QrAnythingState extends State<QrAnything> with WidgetsBindingObserver{
  final store=VaultStore();
  late final Future<void> ready;
  bool locked=false,loaded=false,authenticating=false;
  @override void initState(){
    super.initState();WidgetsBinding.instance.addObserver(this);
    ready=store.init().then((_){if(mounted)setState((){loaded=true;locked=store.lockEnabled;});});
  }
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);super.dispose();}
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(loaded&&store.lockEnabled&&!authenticating&&(state==AppLifecycleState.paused||state==AppLifecycleState.hidden)){
      if(mounted)setState(()=>locked=true);
    }
  }
  Future<void> unlock()async{
    if(authenticating)return;
    setState(()=>authenticating=true);
    final success=await authenticateDevice();
    if(mounted)setState((){authenticating=false;if(success)locked=false;});
  }
  @override Widget build(BuildContext context)=>MaterialApp(
    title:'QR Anything',debugShowCheckedModeBanner:false,
    theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:accent),scaffoldBackgroundColor:const Color(0xfff6f7fa)),
    darkTheme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:accent,brightness:Brightness.dark)),
    themeMode:store.dark?ThemeMode.dark:ThemeMode.light,
    builder:(c,child)=>Stack(fit:StackFit.expand,children:[
      if(child!=null)ExcludeSemantics(excluding:locked,child:TickerMode(enabled:!locked,child:child)),
      if(locked)Material(color:Theme.of(c).colorScheme.surface,child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.lock_outline,size:64),const SizedBox(height:20),Text('Workspace locked',style:Theme.of(c).textTheme.headlineSmall),const SizedBox(height:16),FilledButton.icon(onPressed:authenticating?null:unlock,icon:const Icon(Icons.fingerprint),label:Text(authenticating?'Authenticating…':'Unlock with device authentication'))])))
    ]),
    home:FutureBuilder<void>(future:ready,builder:(context,s){
      if(s.hasError)return const Scaffold(body:Center(child:Padding(padding:EdgeInsets.all(24),child:Text('Could not unlock local storage. Existing data has not been reset. Check device secure storage and retry.'))));
      if(s.connectionState!=ConnectionState.done)return const Scaffold(body:Center(child:CircularProgressIndicator()));
      return Workspace(store:store,themeChanged:()=>setState((){}));
    }),
  );
}
class Workspace extends StatefulWidget{
  final VaultStore store;final VoidCallback themeChanged;
  const Workspace({super.key,required this.store,required this.themeChanged});
  @override State<Workspace> createState()=>_WorkspaceState();
}
class _WorkspaceState extends State<Workspace>{
  int page=0;
  VaultStore get store=>widget.store;
  static const labels=['Home','Scan','Create','Vault','Tools'];
  static const icons=[Icons.home_outlined,Icons.qr_code_scanner,Icons.qr_code_2,Icons.folder_outlined,Icons.build_outlined];
  void go(int i)=>setState(()=>page=i);
  Future<void> save() async {
    try{await store.save();if(mounted)setState((){});}
    catch(_){if(mounted)notice(context,'Local save failed. Check available storage.');rethrow;}
  }
  @override Widget build(BuildContext context){
    final wide=MediaQuery.sizeOf(context).width>=760;
    final screens=<Widget>[Home(store:store,go:go),ScanPage(store:store,onSave:save),CreatePage(store:store,onSave:save),VaultPage(store:store,onSave:save),ToolsPage(store:store,onSave:save,themeChanged:widget.themeChanged)];
    return Scaffold(
      appBar:AppBar(title:Row(children:[Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:accent,borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.qr_code_2,color:Colors.white)),const SizedBox(width:10),const Text('QR Anything',style:TextStyle(fontWeight:FontWeight.w700))]),actions:const [Padding(padding:EdgeInsets.only(right:16),child:Tooltip(message:'Core functions work offline',child:Icon(Icons.shield_outlined)))]),
      body:Row(children:[if(wide)NavigationRail(extended:MediaQuery.sizeOf(context).width>1100,selectedIndex:page,onDestinationSelected:go,labelType:MediaQuery.sizeOf(context).width>1100?NavigationRailLabelType.none:NavigationRailLabelType.all,destinations:List.generate(5,(i)=>NavigationRailDestination(icon:Icon(icons[i]),label:Text(labels[i])))),if(wide)const VerticalDivider(width:1),Expanded(child:KeyedSubtree(key:ValueKey(page),child:screens[page]))]),
      bottomNavigationBar:wide?null:NavigationBar(selectedIndex:page,onDestinationSelected:go,destinations:List.generate(5,(i)=>NavigationDestination(icon:Icon(icons[i]),label:labels[i]))),
    );
  }
}
void notice(BuildContext c,String message)=>ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(message)));
Widget sheet(Widget child)=>Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1000),child:child));
Widget panel(Widget child)=>Card(elevation:0,margin:const EdgeInsets.only(bottom:12),child:Padding(padding:const EdgeInsets.all(16),child:child));
Widget title(BuildContext c,String t,String sub)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t,style:Theme.of(c).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.bold)),const SizedBox(height:5),Text(sub,style:Theme.of(c).textTheme.bodyMedium),const SizedBox(height:20)]);
String newId()=>DateTime.now().microsecondsSinceEpoch.toString();
Future<String?> ask(BuildContext c,String label,{bool secret=false,String initial=''})async{
  final controller=TextEditingController(text:initial);
  final result=await showDialog<String>(context:c,builder:(d)=>AlertDialog(title:Text(label),content:TextField(controller:controller,obscureText:secret,autofocus:true,decoration:InputDecoration(labelText:label),onSubmitted:(v)=>Navigator.pop(d,v)),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(d,controller.text),child:const Text('Continue'))]));
  controller.dispose();return result;
}
Future<bool> confirm(BuildContext c,String message)async=>await showDialog<bool>(context:c,builder:(d)=>AlertDialog(title:const Text('Confirm'),content:Text(message),actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(d,true),child:const Text('Continue'))]))??false;
Future<void> exportBytes(BuildContext context,String name,Uint8List bytes)async{
  try{
    final result=await FilePicker.platform.saveFile(dialogTitle:'Save local file',fileName:name,bytes:bytes);
    if(result!=null && (Platform.isWindows||Platform.isMacOS||Platform.isLinux))await File(result).writeAsBytes(bytes,flush:true);
    if(context.mounted&&result!=null)notice(context,'File saved');
  }catch(_){if(context.mounted)notice(context,'Unable to export file');}
}
Future<void> addRecord(BuildContext c,VaultStore store,Future<void> Function() save,String payload,String format,{String source='Saved',String? raw64})async{
  final kind=classify(payload);
  if(kind=='Authentication secret'){notice(c,'Authentication secrets are not stored in this preview.');return;}
  if(sensitive(payload)&&!await confirm(c,'Save sensitive content in the encrypted device vault?'))return;
  if(!c.mounted)return;
  final name=await ask(c,'Code name',initial:kind);
  if(name==null||!c.mounted)return;
  store.records.insert(0,{'id':newId(),'title':name.trim().isEmpty?kind:name.trim(),'payload':payload,'raw':raw64,'format':format,'kind':kind,'source':source,'favorite':false,'collection':kind,'at':DateTime.now().toIso8601String()});
  try{await save();if(c.mounted)notice(c,'Saved to vault');}catch(_){}
}
class Home extends StatelessWidget{
  final VaultStore store;final ValueChanged<int> go;
  const Home({super.key,required this.store,required this.go});
  @override Widget build(BuildContext c)=>sheet(ListView(padding:const EdgeInsets.all(20),children:[
    title(c,'Your private code toolkit','Scan, create and organize codes without sending them to a server.'),
    Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(color:const Color(0xff152c52),borderRadius:BorderRadius.circular(22)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.qr_code_scanner,color:Colors.white,size:48),const SizedBox(height:16),const Text('Scan anything',style:TextStyle(color:Colors.white,fontSize:28,fontWeight:FontWeight.bold)),const Text('Camera or local image • QR and barcodes',style:TextStyle(color:Color(0xffc9d8f1))),const SizedBox(height:16),FilledButton.icon(onPressed:()=>go(1),icon:const Icon(Icons.camera_alt_outlined),label:const Text('Open scanner'))])),
    const SizedBox(height:16),
    Wrap(spacing:12,runSpacing:12,children:[for(final entry in [(2,Icons.qr_code_2,'Create code'),(3,Icons.folder_outlined,'My vault'),(4,Icons.layers_outlined,'Batch & tools')]) SizedBox(width:155,child:panel(InkWell(onTap:()=>go(entry.$1),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(entry.$2,color:accent,size:28),const SizedBox(height:12),Text(entry.$3,style:const TextStyle(fontWeight:FontWeight.w600))]))))]),
    const SizedBox(height:12),
    Text('Local workspace',style:Theme.of(c).textTheme.titleLarge),
    panel(Row(children:[Expanded(child:ListTile(title:Text(store.records.length.toString()),subtitle:const Text('Codes'))),Expanded(child:ListTile(title:Text(store.products.length.toString()),subtitle:const Text('Products'))),const Icon(Icons.lock_outline)])),
    const Text('No accounts. No ads. External payment, website and Wi-Fi actions are not performed automatically.')
  ]));
}
class ScanPage extends StatefulWidget{
  final VaultStore store;final Future<void> Function() onSave;
  const ScanPage({super.key,required this.store,required this.onSave});
  @override State<ScanPage> createState()=>_ScanPageState();
}
class _ScanPageState extends State<ScanPage>{
  bool camera=false,busy=false,continuous=false,privateScan=false;
  String? error;
  final List<Barcode> found=[];
  Future<void> received(List<Barcode> codes)async{
    if(!mounted)return;
    final added=<Barcode>[];
    for(final b in codes){
      if(!b.isValid||found.any((x)=>x.format==b.format&&base64Encode(x.bytes)==base64Encode(b.bytes)))continue;
      if(found.length>=500)break;found.add(b);added.add(b);
    }
    setState(()=>camera=continuous&&camera);
    if(widget.store.history&&!privateScan){
      for(final b in added){
        if(sensitive(b.text)||b.text.isEmpty)continue;
        widget.store.records.insert(0,{'id':newId(),'title':classify(b.text),'payload':b.text,'raw':base64Encode(b.bytes),'format':b.format.name,'kind':classify(b.text),'source':'History','favorite':false,'collection':'History','at':DateTime.now().toIso8601String()});
      }
      try{await widget.onSave();}catch(_){}
    }
  }
  Future<void> pick()async{
    setState((){busy=true;camera=false;error=null;});
    try{
      final files=await FilePicker.platform.pickFiles(type:FileType.image,allowMultiple:true);
      if(files==null)return;
      for(final f in files.files){
        if(f.size>20*1024*1024){if(mounted)setState(()=>error='Skipped an image larger than 20 MB');continue;}
        final bytes=f.bytes??await File(f.path!).readAsBytes();
        final codes=await const BarcodeReader().readAll(bytes,maxBarcodes:100);
        await received(codes);
      }
      if(mounted&&found.isEmpty)setState(()=>error='No barcode detected. Try a sharper image.');
    }catch(_){if(mounted)setState(()=>error='Could not decode selected image.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> pickPdf()async{
    setState((){busy=true;camera=false;error=null;});
    try{
      final selected=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['pdf']);
      if(selected==null)return;
      final f=selected.files.single;
      if(f.size>25*1024*1024)throw const FormatException('PDF exceeds 25 MB limit');
      final bytes=f.bytes??await File(f.path!).readAsBytes();
      var count=0;
      await for(final raster in Printing.raster(bytes,dpi:160).take(50)){
        if(!mounted)return;
        final image=await raster.toPng();
        await received(await const BarcodeReader().readAll(image,maxBarcodes:100));
        count++;
      }
      if(mounted)setState(()=>error='Processed $count pages (maximum 50 per import).');
    }catch(_){if(mounted)setState(()=>error='PDF could not be rasterized or decoded on this device.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext c)=>sheet(ListView(padding:const EdgeInsets.all(20),children:[
    title(c,'Scan center','Camera, images and continuous collection'),
    Wrap(spacing:8,runSpacing:8,children:[FilledButton.icon(onPressed:busy?null:()=>setState(()=>camera=!camera),icon:Icon(camera?Icons.stop:Icons.camera_alt),label:Text(camera?'Stop camera':'Start camera')),OutlinedButton.icon(onPressed:busy?null:pick,icon:const Icon(Icons.image_outlined),label:const Text('Import images')),OutlinedButton.icon(onPressed:busy?null:pickPdf,icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('Import PDF')),TextButton(onPressed:()=>setState(()=>found.clear()),child:const Text('Clear results'))]),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Continuous mode'),subtitle:const Text('Collect unique codes until stopped'),value:continuous,onChanged:(v)=>setState(()=>continuous=v)),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Private scan session'),subtitle:const Text('Do not add scans to history'),value:privateScan,onChanged:(v)=>setState(()=>privateScan=v)),
    if(camera)SizedBox(height:350,child:ClipRRect(borderRadius:BorderRadius.circular(18),child:BarcodeScanner(template:const ScannerTemplate(closeButton:false,showResult:false,torchButton:true,switchCameraButton:true,zoomButtons:true,mode:ScannerMode.continuous),onDetect:(capture)=>received(capture.barcodes)))),
    if(busy)const LinearProgressIndicator(),
    if(error!=null)Text(error!,style:TextStyle(color:Theme.of(c).colorScheme.error)),
    const SizedBox(height:16),Text('Results ('+found.length.toString()+')',style:Theme.of(c).textTheme.titleLarge),
    if(found.isEmpty)panel(const Padding(padding:EdgeInsets.all(20),child:Text('No codes yet. Start the camera or import an image.'))),
    for(final b in found.reversed)panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(b.format.displayName+' · '+classify(b.text),style:const TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:6),SelectableText(sensitive(b.text)?'Sensitive payload — tap Inspect':b.text.isEmpty?'Binary payload':b.text,maxLines:4),Wrap(children:[TextButton(onPressed:()=>inspect(c,b.text,bytes:b.bytes),child:const Text('Inspect')),TextButton(onPressed:()=>addRecord(c,widget.store,widget.onSave,b.text,b.format.name,raw64:base64Encode(b.bytes)),child:const Text('Save to vault'))])])),
  ]));
}
Future<void> inspect(BuildContext c,String payload,{Uint8List? bytes})async{
  Map<String,String>? tags;
  if(payload.startsWith('000201')){try{tags=inspectEmv(payload);}catch(_){tags={'Status':'Malformed or unsupported payment payload'};}}
  await showDialog<void>(context:c,builder:(d)=>AlertDialog(title:Text(classify(payload)),content:SizedBox(width:500,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[for(final w in warnings(payload))Padding(padding:const EdgeInsets.only(bottom:8),child:Text(w,style:TextStyle(color:Theme.of(d).colorScheme.error))),const Text('Inspect the destination before sharing. Offline checks do not verify trust.'),const SizedBox(height:12),SelectableText(payload),if(bytes!=null)ExpansionTile(title:const Text('Raw bytes (hex)'),children:[SelectableText(bytes.map((b)=>b.toRadixString(16).padLeft(2,'0')).join(' '))]),if(tags!=null)for(final e in tags!.entries)ListTile(dense:true,title:Text(e.key),subtitle:SelectableText(e.value))]))),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Close')),TextButton(onPressed:()async{if(sensitive(payload)&&!await confirm(d,'Copy sensitive content to the system clipboard?'))return;await Clipboard.setData(ClipboardData(text:payload));if(d.mounted)Navigator.pop(d);},child:const Text('Copy payload'))]));
}
class CreatePage extends StatefulWidget{
  final VaultStore store;final Future<void> Function() onSave;
  const CreatePage({super.key,required this.store,required this.onSave});
  @override State<CreatePage> createState()=>_CreatePageState();
}
class _CreatePageState extends State<CreatePage>{
  PayloadTemplate template=templates.first;
  final fields=<String,String>{};
  BarcodeFormat format=BarcodeFormat.qrCode;
  ErrorCorrection ecc=ErrorCorrection.medium;
  Color color=Colors.black;
  ModuleShape shape=ModuleShape.square;
  FinderShape finder=FinderShape.square;
  bool gradient=false;
  Uint8List? logo;
  String heading='',captionText='';
  int version=0;
  String payload='',error='';
  BarcodeSymbol? symbol;
  Uint8List? png;
  bool busy=false,gs1=false;
  int size=1024;
  BarcodeStyle get style=>BarcodeStyle(color:color,
    moduleShape:format==BarcodeFormat.qrCode?shape:ModuleShape.square,
    finderShape:format==BarcodeFormat.qrCode?finder:FinderShape.square,
    gradient:gradient&&format==BarcodeFormat.qrCode?LinearGradient(colors:[color,const Color(0xff152c52)]):null,
    logo:logo!=null&&format==BarcodeFormat.qrCode?BarcodeLogo(MemoryImage(logo!)):null,
    title:heading.isEmpty?null:BarcodeCaption(heading),
    caption:captionText.isEmpty?null:BarcodeCaption(captionText));
  Future<void> selectLogo()async{
    final f=await FilePicker.platform.pickFiles(type:FileType.image);
    if(f==null||!mounted)return;
    if(f.files.single.size>2*1024*1024){notice(context,'Choose a logo smaller than 2 MB');return;}
    try{
      final selected=f.files.single;
      final bytes=selected.bytes??await File(selected.path!).readAsBytes();
      if(mounted)setState((){logo=bytes;clear();});
    }catch(_){if(mounted)notice(context,'Could not load logo');}
  }
  void clear(){symbol=null;png=null;error='';}
  Future<void> generate()async{
    setState((){busy=true;clear();});
    try{
      var text=buildPayload(template.name,fields);
      final baseLength={'ean13':12,'ean8':7,'upcA':11}[format.name];
      if(baseLength!=null&&text.length==baseLength&&RegExp(r'^\d+
      if(utf8.encode(text).length>16000)throw const FormatException('Payload too large');
      final writer=BarcodeWriter(format,errorCorrection:format==BarcodeFormat.qrCode?(logo!=null?ErrorCorrection.high:ecc):null,version:format==BarcodeFormat.qrCode&&version>0?version:null,gs1:gs1);
      final built=await writer.encode(text);
      final image=await style.toPng(built,size:size);
      final decoded=await BarcodeReader(formats:{format}).read(image);
      if(decoded==null||!decoded.isValid||decoded.text!=text)throw const FormatException('Export did not round-trip exactly. Check data, format or appearance.');
      if(mounted)setState((){payload=text;symbol=built;png=image;});
    }catch(e){if(mounted)setState(()=>error=e is FormatException?e.message:'Encoding or validation failed. Check format and payload.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> print()async{
    final data=png;if(data==null)return;
    if(sensitive(payload)&&!await confirm(context,'Send this sensitive code to the printing system?'))return;
    final doc=pw.Document();doc.addPage(pw.Page(pageFormat:PdfPageFormat.a4,build:(_)=>pw.Center(child:pw.Image(pw.MemoryImage(data),width:180,height:180,fit:pw.BoxFit.contain))));
    await Printing.layoutPdf(onLayout:(_)=>doc.save());
  }
  @override Widget build(BuildContext c){
    final editor=panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      DropdownButtonFormField<PayloadTemplate>(initialValue:template,isExpanded:true,decoration:const InputDecoration(labelText:'Content type'),items:templates.map((t)=>DropdownMenuItem(value:t,child:Text(t.name))).toList(),onChanged:busy?null:(v)=>setState((){template=v!;fields.clear();clear();})),
      const SizedBox(height:12),
      for(final field in template.fields)Padding(padding:const EdgeInsets.only(bottom:12),child:TextFormField(key:ValueKey(template.name+field),enabled:!busy,obscureText:field=='Password'||field=='Base32 secret',decoration:InputDecoration(labelText:field,border:const OutlineInputBorder(),hintText:field=='Security'?'WPA, WEP, SAE, nopass':null),maxLines:field=='Text'||field=='Payload'||field=='JSON'?4:1,onChanged:(v){fields[field]=v;setState(clear);})),
      DropdownButtonFormField<BarcodeFormat>(initialValue:format,isExpanded:true,decoration:const InputDecoration(labelText:'Barcode format'),items:BarcodeFormat.values.where((f)=>f.canWrite).map((f)=>DropdownMenuItem(value:f,child:Text(f.displayName,overflow:TextOverflow.ellipsis))).toList(),onChanged:busy?null:(v)=>setState((){format=v!;clear();})),
      if(format==BarcodeFormat.qrCode)...[
        DropdownButtonFormField<ErrorCorrection>(initialValue:ecc,decoration:const InputDecoration(labelText:'Error correction'),items:ErrorCorrection.values.map((e)=>DropdownMenuItem(value:e,child:Text(e.name))).toList(),onChanged:busy?null:(v)=>setState((){ecc=v!;clear();})),
        DropdownButtonFormField<ModuleShape>(initialValue:shape,decoration:const InputDecoration(labelText:'Module style'),items:ModuleShape.values.map((s)=>DropdownMenuItem(value:s,child:Text(s.name))).toList(),onChanged:busy?null:(v)=>setState((){shape=v!;clear();})),
        DropdownButtonFormField<FinderShape>(initialValue:finder,decoration:const InputDecoration(labelText:'Finder pattern'),items:FinderShape.values.map((s)=>DropdownMenuItem(value:s,child:Text(s.name))).toList(),onChanged:busy?null:(v)=>setState((){finder=v!;clear();})),
        DropdownButtonFormField<int>(initialValue:version,decoration:const InputDecoration(labelText:'QR version'),items:List.generate(41,(i)=>DropdownMenuItem(value:i,child:Text(i==0?'Automatic':i.toString()))),onChanged:busy?null:(v)=>setState((){version=v!;clear();})),
        SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Dark gradient'),value:gradient,onChanged:busy?null:(v)=>setState((){gradient=v;clear();})),
        Wrap(spacing:8,children:[OutlinedButton.icon(onPressed:busy?null:selectLogo,icon:const Icon(Icons.image),label:Text(logo==null?'Add local logo':'Replace logo')),if(logo!=null)TextButton(onPressed:busy?null:()=>setState((){logo=null;clear();}),child:const Text('Remove logo'))]),
        if(logo!=null)const Text('Logo uses high error correction. Export must pass decoding.'),
      ],
      TextFormField(enabled:!busy,decoration:const InputDecoration(labelText:'Optional heading'),maxLength:60,onChanged:(v)=>setState((){heading=v;clear();})),
      TextFormField(enabled:!busy,decoration:const InputDecoration(labelText:'Optional caption'),maxLength:60,onChanged:(v)=>setState((){captionText=v;clear();})),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('GS1 encoding'),value:gs1,onChanged:busy?null:(v)=>setState((){gs1=v;clear();})),
      const Text('Foreground color'),Wrap(spacing:8,children:[for(final col in [Colors.black,const Color(0xff193a72),const Color(0xff07543c),const Color(0xff542585),const Color(0xff951833)])IconButton(tooltip:'Select color',onPressed:busy?null:()=>setState((){color=col;clear();}),icon:Icon(color==col?Icons.check_circle:Icons.circle,color:col,size:32))]),
      Text('Export size: $size px'),Slider(value:size.toDouble(),min:512,max:2048,divisions:6,onChanged:busy?null:(v)=>setState((){size=v.round();clear();})),
      FilledButton.icon(onPressed:busy?null:generate,icon:const Icon(Icons.auto_awesome),label:Text(busy?'Validating…':'Generate & verify')),
      if(error.isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:Text(error,style:TextStyle(color:Theme.of(c).colorScheme.error))),
    ]));
    final preview=panel(Column(children:[
      const Text('Verified preview',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
      const SizedBox(height:16),
      Container(color:Colors.white,padding:const EdgeInsets.all(12),child:png==null?const SizedBox(height:230,child:Center(child:Icon(Icons.qr_code_2,size:96,color:Colors.grey))):Image.memory(png!,height:260,fit:BoxFit.contain,filterQuality:FilterQuality.none)),
      if(png!=null)...[
        const SizedBox(height:12),const Text('Round-trip payload matched',style:TextStyle(color:Colors.green)),
        Wrap(spacing:8,runSpacing:8,children:[
          OutlinedButton(onPressed:()=>addRecord(c,widget.store,widget.onSave,payload,format.name,source:'Generated'),child:const Text('Save')),
          OutlinedButton(onPressed:()async{if(sensitive(payload)&&!await confirm(c,'Export sensitive code to a file?'))return;if(c.mounted)await exportBytes(c,'qr-anything.png',png!);},child:const Text('PNG')),
          OutlinedButton(onPressed:()async{if(sensitive(payload)&&!await confirm(c,'Export sensitive code to a file?'))return;final svg=await style.toSvg(symbol!,size:size);if(c.mounted)await exportBytes(c,'qr-anything.svg',Uint8List.fromList(utf8.encode(svg)));},child:const Text('SVG')),
          OutlinedButton(onPressed:print,child:const Text('Print')),
          TextButton(onPressed:()=>inspect(c,payload),child:const Text('Inspect')),
        ]),
      ]else const Text('Complete the form to preview a real code.'),
    ]));
    return sheet(ListView(padding:const EdgeInsets.all(20),children:[title(c,'Creation studio','Design a QR code or a professional barcode. Every generated PNG is checked locally.'),LayoutBuilder(builder:(_,bounds)=>bounds.maxWidth>700?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:editor),const SizedBox(width:16),Expanded(child:preview)]):Column(children:[editor,preview]))]));
  }
}
class VaultPage extends StatefulWidget{
  final VaultStore store;final Future<void> Function() onSave;
  const VaultPage({super.key,required this.store,required this.onSave});
  @override State<VaultPage> createState()=>_VaultPageState();
}
class _VaultPageState extends State<VaultPage>{
  String search='',filter='All';
  @override Widget build(BuildContext c){
    final records=widget.store.records.where((r){
      if(filter=='Favorites'&&r['favorite']!=true)return false;
      if(filter=='Payments'&&r['kind']!='Payment')return false;
      if(filter=='History'&&r['source']!='History')return false;
      return (r['title'].toString()+' '+r['collection'].toString()+' '+r['kind'].toString()).toLowerCase().contains(search.toLowerCase());
    }).toList();
    return sheet(ListView(padding:const EdgeInsets.all(20),children:[title(c,'Code vault','Encrypted at rest on this device. No cloud synchronization.'),
      TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search names, collections and types',border:OutlineInputBorder()),onChanged:(v)=>setState(()=>search=v)),
      const SizedBox(height:12),Wrap(spacing:8,children:[for(final f in ['All','Favorites','Payments','History'])ChoiceChip(label:Text(f),selected:filter==f,onSelected:(_)=>setState(()=>filter=f))]),
      const SizedBox(height:12),
      if(records.isEmpty)panel(const Text('No matching saved codes.')),
      for(final r in records)panel(Row(children:[const Icon(Icons.qr_code_2,size:30),const SizedBox(width:12),Expanded(child:InkWell(onTap:()async{
        final payload=r['payload'] as String;
        final raw=r['raw'] as String?;
        final sym=BarcodeFormat.values.byName(r['format'] as String);
        await showDialog<void>(context:c,builder:(d)=>AlertDialog(title:Text(r['title'].toString()),content:SizedBox(width:320,child:SingleChildScrollView(child:Column(children:[if(r['kind']=='Payment')const Text('Re-encoded original data. Check the recipient and expiry in the official provider app.'),if(!sym.canWrite)const Text('This read-only symbology cannot be regenerated.')else if(raw!=null&&payload.isEmpty)BarcodeView.bytes(base64Decode(raw),writer:BarcodeWriter(sym),width:260)else BarcodeView(payload,writer:BarcodeWriter(sym),width:260),TextButton(onPressed:()=>inspect(d,payload),child:const Text('Inspect data'))]))),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Close'))]));
      },child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(r['title'].toString(),style:const TextStyle(fontWeight:FontWeight.w600)),Text(r['kind'].toString()+' · '+r['collection'].toString()),Text(r['format'].toString(),style:Theme.of(c).textTheme.bodySmall)]))),IconButton(tooltip:'Favorite',icon:Icon(r['favorite']==true?Icons.star:Icons.star_border),onPressed:()async{setState(()=>r['favorite']=r['favorite']!=true);try{await widget.onSave();}catch(_){}}),PopupMenuButton<String>(onSelected:(v)async{
        if(v=='delete'){if(!await confirm(c,'Delete this local code?'))return;widget.store.records.remove(r);}
        else {final val=await ask(c,v=='rename'?'Code name':'Collection',initial:r[v=='rename'?'title':'collection'].toString());if(val==null)return;r[v=='rename'?'title':'collection']=val;}
        if(mounted)setState((){});try{await widget.onSave();}catch(_){}
      },itemBuilder:(_)=>const [PopupMenuItem(value:'rename',child:Text('Rename')),PopupMenuItem(value:'collection',child:Text('Move collection')),PopupMenuItem(value:'delete',child:Text('Delete'))])]))
    ]));
  }
}
class ToolsPage extends StatelessWidget{
  final VaultStore store;final Future<void> Function() onSave;final VoidCallback themeChanged;
  const ToolsPage({super.key,required this.store,required this.onSave,required this.themeChanged});
  void open(BuildContext c,Widget page)=>Navigator.push(c,MaterialPageRoute<void>(builder:(_)=>page));
  @override Widget build(BuildContext c)=>sheet(ListView(padding:const EdgeInsets.all(20),children:[
    title(c,'Tools & settings','Batch generation, inventory, checksums and local backup'),
    panel(Column(children:[ListTile(leading:const Icon(Icons.print_outlined),title:const Text('Label sheet studio'),subtitle:const Text('Vector PDF labels with configurable grid'),onTap:()=>open(c,const LabelPage())),ListTile(leading:const Icon(Icons.layers),title:const Text('Batch QR generation'),subtitle:const Text('One code per line → verified PNG ZIP'),onTap:()=>open(c,const BatchPage())),ListTile(leading:const Icon(Icons.inventory_2_outlined),title:const Text('Inventory'),subtitle:const Text('Product records and stock movements'),onTap:()=>open(c,InventoryPage(store:store,onSave:onSave))),ListTile(leading:const Icon(Icons.code),title:const Text('Developer utilities'),subtitle:const Text('GTIN, Base64, URL and CRC'),onTap:()=>open(c,const DeveloperPage()))])),
    panel(Column(children:[SwitchListTile(title:const Text('Lock workspace with device authentication'),subtitle:const Text('Locks when the application goes into the background'),value:store.lockEnabled,onChanged:(v)async{
      if(!await authenticateDevice()){if(c.mounted)notice(c,'Device authentication unavailable or cancelled');return;}
      store.lockEnabled=v;try{await onSave();}catch(_){}
    }),SwitchListTile(title:const Text('Save ordinary scan history'),subtitle:const Text('Known sensitive content is excluded'),value:store.history,onChanged:(v)async{store.history=v;try{await onSave();}catch(_){}}),SwitchListTile(title:const Text('Dark appearance'),value:store.dark,onChanged:(v)async{store.dark=v;themeChanged();try{await onSave();}catch(_){}}),ListTile(leading:const Icon(Icons.delete_outline),title:const Text('Clear scan history'),onTap:()async{if(!await confirm(c,'Delete all automatically saved history?'))return;store.records.removeWhere((r)=>r['source']=='History');try{await onSave();}catch(_){}})])),
    panel(Column(children:[ListTile(leading:const Icon(Icons.backup_outlined),title:const Text('Encrypted backup'),onTap:()async{final password=await ask(c,'Backup password (12+ characters)',secret:true);if(password==null||!c.mounted)return;try{final data=await store.backup(password);if(c.mounted)await exportBytes(c,'qr-anything.qra',data);}catch(_){if(c.mounted)notice(c,'Backup failed. Use at least 12 characters.');}}),ListTile(leading:const Icon(Icons.restore),title:const Text('Restore encrypted backup'),subtitle:const Text('Replaces existing local workspace'),onTap:()async{if(!await confirm(c,'Restore will replace existing codes and products. Continue?')||!c.mounted)return;final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['qra']);if(picked==null||!c.mounted)return;final file=picked.files.single;if(file.size>64*1024*1024){notice(c,'Backup exceeds size limit');return;}final pw=await ask(c,'Backup password',secret:true);if(pw==null)return;try{await store.restore(file.bytes??await File(file.path!).readAsBytes(),pw);await onSave();themeChanged();if(c.mounted)notice(c,'Restored');}catch(_){if(c.mounted)notice(c,'Restore failed: incorrect password, invalid file or storage error.');}})])),
    const Text('QR Anything • Preview 0.2.0\nOffline processing. No tracking or ads. Payment checks do not confirm recipient identity. Local exports leave the encrypted vault and may be accessible to other apps.'),
  ]));
}
class BatchPage extends StatefulWidget{
  const BatchPage({super.key});
  @override State<BatchPage> createState()=>_BatchPageState();
}
class _BatchPageState extends State<BatchPage>{
  final input=TextEditingController();bool busy=false,cancel=false;String status='';
  @override void dispose(){cancel=true;input.dispose();super.dispose();}
  Future<void> run()async{
    final lines=input.text.split('\n').where((s)=>s.trim().isNotEmpty).toList();
    if(lines.isEmpty||lines.length>250){setState(()=>status='Enter 1–250 nonempty lines');return;}
    if(lines.any(sensitive)){setState(()=>status='Sensitive payloads are excluded from batch export.');return;}
    setState((){busy=true;cancel=false;status='Starting…';});
    try{
      final archive=Archive();final rows=<List<String>>[['index','status']];
      for(var i=0;i<lines.length;i++){
        if(cancel||!mounted)return;
        try{
          final png=await const BarcodeWriter(BarcodeFormat.qrCode).toPng(lines[i],size:512);
          final b=await const BarcodeReader(formats:{BarcodeFormat.qrCode}).read(png);
          if(b?.text!=lines[i])throw StateError('Mismatch');
          archive.addFile(ArchiveFile('code-'+(i+1).toString()+'.png',png.length,png));rows.add([(i+1).toString(),'verified']);
        }catch(_){rows.add([(i+1).toString(),'failed']);}
        if(mounted)setState(()=>status='Processed '+(i+1).toString()+'/'+lines.length.toString());
      }
      final report=utf8.encode(const ListToCsvConverter().convert(rows));
      archive.addFile(ArchiveFile('report.csv',report.length,report));
      final zip=ZipEncoder().encode(archive);
      if(mounted&&!cancel)await exportBytes(context,'qr-batch.zip',Uint8List.fromList(zip));
    }catch(_){if(mounted)setState(()=>status='Batch export failed');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Batch generator')),body:sheet(ListView(padding:const EdgeInsets.all(20),children:[const Text('Enter one payload per line. Up to 250 codes per job. Each successful PNG is decoded before export.'),const SizedBox(height:12),TextField(controller:input,maxLines:12,enabled:!busy,decoration:const InputDecoration(border:OutlineInputBorder(),hintText:'ITEM-001\nITEM-002')),const SizedBox(height:12),FilledButton(onPressed:busy?()=>setState(()=>cancel=true):run,child:Text(busy?'Cancel':'Generate ZIP')),Text(status)])));
}
class InventoryPage extends StatefulWidget{
  final VaultStore store;final Future<void> Function() onSave;
  const InventoryPage({super.key,required this.store,required this.onSave});
  @override State<InventoryPage> createState()=>_InventoryPageState();
}
class _InventoryPageState extends State<InventoryPage>{
  int quantity(String code)=>widget.store.movements.where((m)=>m['code']==code).fold(0,(a,m)=>a+(m['delta'] as int));
  Future<void> add()async{
    final name=await ask(context,'Product name');if(name==null||name.trim().isEmpty||!mounted)return;
    final code=await ask(context,'Barcode or SKU');if(code==null||code.trim().isEmpty||!mounted)return;
    if(widget.store.products.any((p)=>p['code']==code)){notice(context,'Product code already exists');return;}
    setState(()=>widget.store.products.add({'name':name,'code':code,'at':DateTime.now().toIso8601String()}));
    try{await widget.onSave();}catch(_){}
  }
  Future<void> move(String code,int sign)async{
    final input=await ask(context,sign==1?'Stock in quantity':'Stock out quantity');
    final n=int.tryParse(input??'');if(n==null||n<=0||n>1000000||!mounted)return;
    if(quantity(code)+n*sign<0){notice(context,'Insufficient stock');return;}
    setState(()=>widget.store.movements.add({'code':code,'delta':n*sign,'at':DateTime.now().toIso8601String()}));
    try{await widget.onSave();}catch(_){}
  }
  String csvSafe(String v)=>RegExp(r'^[=+\-@\t\r]').hasMatch(v)?"'"+v:v;
  @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Inventory')),body:sheet(ListView(padding:const EdgeInsets.all(20),children:[title(c,'Local inventory','Stock is calculated from recorded movements.'),Wrap(spacing:8,children:[FilledButton.icon(onPressed:add,icon:const Icon(Icons.add),label:const Text('Product')),OutlinedButton(onPressed:()async{final csv=const ListToCsvConverter().convert([['code','name','stock'],for(final p in widget.store.products)[csvSafe(p['code'] as String),csvSafe(p['name'] as String),quantity(p['code'] as String)]]);await exportBytes(c,'inventory.csv',Uint8List.fromList(utf8.encode(csv)));},child:const Text('Export CSV'))]),const SizedBox(height:12),for(final p in widget.store.products)panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(p['name'] as String,style:const TextStyle(fontWeight:FontWeight.bold)),Text(p['code'] as String),Text('Stock: '+quantity(p['code'] as String).toString()),Wrap(children:[TextButton(onPressed:()=>move(p['code'] as String,1),child:const Text('Stock in')),TextButton(onPressed:()=>move(p['code'] as String,-1),child:const Text('Stock out'))])]))])));
}
class DeveloperPage extends StatefulWidget{
  const DeveloperPage({super.key});
  @override State<DeveloperPage> createState()=>_DeveloperPageState();
}
class _DeveloperPageState extends State<DeveloperPage>{
  final input=TextEditingController();String output='';
  @override void dispose(){input.dispose();super.dispose();}
  void convert(String action){
    try{final s=input.text;setState(()=>output=switch(action){'GTIN'=>s+checkDigit(s),'CRC16'=>crc16(s).toRadixString(16).padLeft(4,'0').toUpperCase(),'Base64 encode'=>base64Encode(utf8.encode(s)),'Base64 decode'=>utf8.decode(base64Decode(s)),'URL encode'=>Uri.encodeComponent(s),'URL decode'=>Uri.decodeComponent(s),'JSON'=>const JsonEncoder.withIndent('  ').convert(jsonDecode(s)),_=>s});}
    catch(_){setState(()=>output='Invalid input for this operation');}
  }
  @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Developer utilities')),body:sheet(ListView(padding:const EdgeInsets.all(20),children:[TextField(controller:input,maxLines:6,decoration:const InputDecoration(border:OutlineInputBorder(),labelText:'Input')),const SizedBox(height:12),Wrap(spacing:8,children:[for(final a in ['GTIN','CRC16','Base64 encode','Base64 decode','URL encode','URL decode','JSON'])OutlinedButton(onPressed:()=>convert(a),child:Text(a))]),panel(SelectableText(output)),TextButton(onPressed:()async{if(!await confirm(c,'Copy output to the clipboard?'))return;await Clipboard.setData(ClipboardData(text:output));},child:const Text('Copy output'))])));
}
).hasMatch(text))text+=checkDigit(text);
      if(utf8.encode(text).length>16000)throw const FormatException('Payload too large');
      final writer=BarcodeWriter(format,errorCorrection:format==BarcodeFormat.qrCode?ecc:null,gs1:gs1);
      final built=await writer.encode(text);
      final image=await style.toPng(built,size:size);
      final decoded=await BarcodeReader(formats:{format}).read(image);
      if(decoded==null||!decoded.isValid||decoded.text!=text)throw const FormatException('Export did not round-trip exactly. Check data, format or appearance.');
      if(mounted)setState((){payload=text;symbol=built;png=image;});
    }catch(e){if(mounted)setState(()=>error=e is FormatException?e.message:'Encoding or validation failed. Check format and payload.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> print()async{
    final data=png;if(data==null)return;
    if(sensitive(payload)&&!await confirm(context,'Send this sensitive code to the printing system?'))return;
    final doc=pw.Document();doc.addPage(pw.Page(pageFormat:PdfPageFormat.a4,build:(_)=>pw.Center(child:pw.Image(pw.MemoryImage(data),width:180,height:180,fit:pw.BoxFit.contain))));
    await Printing.layoutPdf(onLayout:(_)=>doc.save());
  }
  @override Widget build(BuildContext c){
    final editor=panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      DropdownButtonFormField<PayloadTemplate>(initialValue:template,isExpanded:true,decoration:const InputDecoration(labelText:'Content type'),items:templates.map((t)=>DropdownMenuItem(value:t,child:Text(t.name))).toList(),onChanged:busy?null:(v)=>setState((){template=v!;fields.clear();clear();})),
      const SizedBox(height:12),
      for(final field in template.fields)Padding(padding:const EdgeInsets.only(bottom:12),child:TextFormField(key:ValueKey(template.name+field),enabled:!busy,obscureText:field=='Password'||field=='Base32 secret',decoration:InputDecoration(labelText:field,border:const OutlineInputBorder(),hintText:field=='Security'?'WPA, WEP, SAE, nopass':null),maxLines:field=='Text'||field=='Payload'||field=='JSON'?4:1,onChanged:(v){fields[field]=v;setState(clear);})),
      DropdownButtonFormField<BarcodeFormat>(initialValue:format,isExpanded:true,decoration:const InputDecoration(labelText:'Barcode format'),items:BarcodeFormat.values.where((f)=>f.canWrite).map((f)=>DropdownMenuItem(value:f,child:Text(f.displayName,overflow:TextOverflow.ellipsis))).toList(),onChanged:busy?null:(v)=>setState((){format=v!;clear();})),
      if(format==BarcodeFormat.qrCode)...[
        DropdownButtonFormField<ErrorCorrection>(initialValue:ecc,decoration:const InputDecoration(labelText:'Error correction'),items:ErrorCorrection.values.map((e)=>DropdownMenuItem(value:e,child:Text(e.name))).toList(),onChanged:busy?null:(v)=>setState((){ecc=v!;clear();})),
        DropdownButtonFormField<ModuleShape>(initialValue:shape,decoration:const InputDecoration(labelText:'Module style'),items:ModuleShape.values.map((s)=>DropdownMenuItem(value:s,child:Text(s.name))).toList(),onChanged:busy?null:(v)=>setState((){shape=v!;clear();})),
      ],
      SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('GS1 encoding'),value:gs1,onChanged:busy?null:(v)=>setState((){gs1=v;clear();})),
      const Text('Foreground color'),Wrap(spacing:8,children:[for(final col in [Colors.black,const Color(0xff193a72),const Color(0xff07543c),const Color(0xff542585),const Color(0xff951833)])IconButton(tooltip:'Select color',onPressed:busy?null:()=>setState((){color=col;clear();}),icon:Icon(color==col?Icons.check_circle:Icons.circle,color:col,size:32))]),
      Text('Export size: $size px'),Slider(value:size.toDouble(),min:512,max:2048,divisions:6,onChanged:busy?null:(v)=>setState((){size=v.round();clear();})),
      FilledButton.icon(onPressed:busy?null:generate,icon:const Icon(Icons.auto_awesome),label:Text(busy?'Validating…':'Generate & verify')),
      if(error.isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:Text(error,style:TextStyle(color:Theme.of(c).colorScheme.error))),
    ]));
    final preview=panel(Column(children:[
      const Text('Verified preview',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
      const SizedBox(height:16),
      Container(color:Colors.white,padding:const EdgeInsets.all(12),child:png==null?const SizedBox(height:230,child:Center(child:Icon(Icons.qr_code_2,size:96,color:Colors.grey))):Image.memory(png!,height:260,fit:BoxFit.contain,filterQuality:FilterQuality.none)),
      if(png!=null)...[
        const SizedBox(height:12),const Text('Round-trip payload matched',style:TextStyle(color:Colors.green)),
        Wrap(spacing:8,runSpacing:8,children:[
          OutlinedButton(onPressed:()=>addRecord(c,widget.store,widget.onSave,payload,format.name,source:'Generated'),child:const Text('Save')),
          OutlinedButton(onPressed:()async{if(sensitive(payload)&&!await confirm(c,'Export sensitive code to a file?'))return;if(c.mounted)await exportBytes(c,'qr-anything.png',png!);},child:const Text('PNG')),
          OutlinedButton(onPressed:()async{if(sensitive(payload)&&!await confirm(c,'Export sensitive code to a file?'))return;final svg=await style.toSvg(symbol!);if(c.mounted)await exportBytes(c,'qr-anything.svg',Uint8List.fromList(utf8.encode(svg)));},child:const Text('SVG')),
          OutlinedButton(onPressed:print,child:const Text('Print')),
          TextButton(onPressed:()=>inspect(c,payload),child:const Text('Inspect')),
        ]),
      ]else const Text('Complete the form to preview a real code.'),
    ]));
    return sheet(ListView(padding:const EdgeInsets.all(20),children:[title(c,'Creation studio','Design a QR code or a professional barcode. Every generated PNG is checked locally.'),LayoutBuilder(builder:(_,bounds)=>bounds.maxWidth>700?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:editor),const SizedBox(width:16),Expanded(child:preview)]):Column(children:[editor,preview]))]));
  }
}
class VaultPage extends StatefulWidget{
  final VaultStore store;final Future<void> Function() onSave;
  const VaultPage({super.key,required this.store,required this.onSave});
  @override State<VaultPage> createState()=>_VaultPageState();
}
class _VaultPageState extends State<VaultPage>{
  String search='',filter='All';
  @override Widget build(BuildContext c){
    final records=widget.store.records.where((r){
      if(filter=='Favorites'&&r['favorite']!=true)return false;
      if(filter=='Payments'&&r['kind']!='Payment')return false;
      if(filter=='History'&&r['source']!='History')return false;
      return (r['title'].toString()+' '+r['collection'].toString()+' '+r['kind'].toString()).toLowerCase().contains(search.toLowerCase());
    }).toList();
    return sheet(ListView(padding:const EdgeInsets.all(20),children:[title(c,'Code vault','Encrypted at rest on this device. No cloud synchronization.'),
      TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search names, collections and types',border:OutlineInputBorder()),onChanged:(v)=>setState(()=>search=v)),
      const SizedBox(height:12),Wrap(spacing:8,children:[for(final f in ['All','Favorites','Payments','History'])ChoiceChip(label:Text(f),selected:filter==f,onSelected:(_)=>setState(()=>filter=f))]),
      const SizedBox(height:12),
      if(records.isEmpty)panel(const Text('No matching saved codes.')),
      for(final r in records)panel(Row(children:[const Icon(Icons.qr_code_2,size:30),const SizedBox(width:12),Expanded(child:InkWell(onTap:()async{
        final payload=r['payload'] as String;
        final raw=r['raw'] as String?;
        await showDialog<void>(context:c,builder:(d)=>AlertDialog(title:Text(r['title'].toString()),content:SizedBox(width:320,child:SingleChildScrollView(child:Column(children:[if(r['kind']=='Payment')const Text('Re-encoded original data. Check the recipient and expiry in the official provider app.'),if(raw!=null)BarcodeView.bytes(base64Decode(raw),writer:BarcodeWriter(BarcodeFormat.values.byName(r['format'] as String)),width:260)else BarcodeView(payload,writer:BarcodeWriter(BarcodeFormat.values.byName(r['format'] as String)),width:260),TextButton(onPressed:()=>inspect(d,payload),child:const Text('Inspect data'))]))),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Close'))]));
      },child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(r['title'].toString(),style:const TextStyle(fontWeight:FontWeight.w600)),Text(r['kind'].toString()+' · '+r['collection'].toString()),Text(r['format'].toString(),style:Theme.of(c).textTheme.bodySmall)]))),IconButton(tooltip:'Favorite',icon:Icon(r['favorite']==true?Icons.star:Icons.star_border),onPressed:()async{setState(()=>r['favorite']=r['favorite']!=true);try{await widget.onSave();}catch(_){}}),PopupMenuButton<String>(onSelected:(v)async{
        if(v=='delete'){if(!await confirm(c,'Delete this local code?'))return;widget.store.records.remove(r);}
        else {final val=await ask(c,v=='rename'?'Code name':'Collection',initial:r[v=='rename'?'title':'collection'].toString());if(val==null)return;r[v=='rename'?'title':'collection']=val;}
        if(mounted)setState((){});try{await widget.onSave();}catch(_){}
      },itemBuilder:(_)=>const [PopupMenuItem(value:'rename',child:Text('Rename')),PopupMenuItem(value:'collection',child:Text('Move collection')),PopupMenuItem(value:'delete',child:Text('Delete'))])]))
    ]));
  }
}
class ToolsPage extends StatelessWidget{
  final VaultStore store;final Future<void> Function() onSave;final VoidCallback themeChanged;
  const ToolsPage({super.key,required this.store,required this.onSave,required this.themeChanged});
  void open(BuildContext c,Widget page)=>Navigator.push(c,MaterialPageRoute<void>(builder:(_)=>page));
  @override Widget build(BuildContext c)=>sheet(ListView(padding:const EdgeInsets.all(20),children:[
    title(c,'Tools & settings','Batch generation, inventory, checksums and local backup'),
    panel(Column(children:[ListTile(leading:const Icon(Icons.layers),title:const Text('Batch QR generation'),subtitle:const Text('One code per line → verified PNG ZIP'),onTap:()=>open(c,const BatchPage())),ListTile(leading:const Icon(Icons.inventory_2_outlined),title:const Text('Inventory'),subtitle:const Text('Product records and stock movements'),onTap:()=>open(c,InventoryPage(store:store,onSave:onSave))),ListTile(leading:const Icon(Icons.code),title:const Text('Developer utilities'),subtitle:const Text('GTIN, Base64, URL and CRC'),onTap:()=>open(c,const DeveloperPage()))])),
    panel(Column(children:[SwitchListTile(title:const Text('Save ordinary scan history'),subtitle:const Text('Known sensitive content is excluded'),value:store.history,onChanged:(v)async{store.history=v;try{await onSave();}catch(_){}}),SwitchListTile(title:const Text('Dark appearance'),value:store.dark,onChanged:(v)async{store.dark=v;themeChanged();try{await onSave();}catch(_){}}),ListTile(leading:const Icon(Icons.delete_outline),title:const Text('Clear scan history'),onTap:()async{if(!await confirm(c,'Delete all automatically saved history?'))return;store.records.removeWhere((r)=>r['source']=='History');try{await onSave();}catch(_){}})])),
    panel(Column(children:[ListTile(leading:const Icon(Icons.backup_outlined),title:const Text('Encrypted backup'),onTap:()async{final password=await ask(c,'Backup password (12+ characters)',secret:true);if(password==null||!c.mounted)return;try{final data=await store.backup(password);if(c.mounted)await exportBytes(c,'qr-anything.qra',data);}catch(_){if(c.mounted)notice(c,'Backup failed. Use at least 12 characters.');}}),ListTile(leading:const Icon(Icons.restore),title:const Text('Restore encrypted backup'),subtitle:const Text('Replaces existing local workspace'),onTap:()async{if(!await confirm(c,'Restore will replace existing codes and products. Continue?')||!c.mounted)return;final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['qra']);if(picked==null||!c.mounted)return;final file=picked.files.single;if(file.size>64*1024*1024){notice(c,'Backup exceeds size limit');return;}final pw=await ask(c,'Backup password',secret:true);if(pw==null)return;try{await store.restore(file.bytes??await File(file.path!).readAsBytes(),pw);await onSave();themeChanged();if(c.mounted)notice(c,'Restored');}catch(_){if(c.mounted)notice(c,'Restore failed: incorrect password, invalid file or storage error.');}})])),
    const Text('QR Anything • Preview 0.1.0\nOffline processing. No tracking or ads. Payment checks do not confirm recipient identity. Local exports leave the encrypted vault and may be accessible to other apps.'),
  ]));
}
class BatchPage extends StatefulWidget{
  const BatchPage({super.key});
  @override State<BatchPage> createState()=>_BatchPageState();
}
class _BatchPageState extends State<BatchPage>{
  final input=TextEditingController();bool busy=false,cancel=false;String status='';
  @override void dispose(){cancel=true;input.dispose();super.dispose();}
  Future<void> run()async{
    final lines=input.text.split('\n').where((s)=>s.trim().isNotEmpty).toList();
    if(lines.isEmpty||lines.length>250){setState(()=>status='Enter 1–250 nonempty lines');return;}
    if(lines.any(sensitive)){setState(()=>status='Sensitive payloads are excluded from batch export.');return;}
    setState((){busy=true;cancel=false;status='Starting…';});
    try{
      final archive=Archive();final rows=<List<String>>[['index','status']];
      for(var i=0;i<lines.length;i++){
        if(cancel||!mounted)return;
        try{
          final png=await const BarcodeWriter(BarcodeFormat.qrCode).toPng(lines[i],size:512);
          final b=await const BarcodeReader(formats:{BarcodeFormat.qrCode}).read(png);
          if(b?.text!=lines[i])throw StateError('Mismatch');
          archive.addFile(ArchiveFile('code-'+(i+1).toString()+'.png',png.length,png));rows.add([(i+1).toString(),'verified']);
        }catch(_){rows.add([(i+1).toString(),'failed']);}
        if(mounted)setState(()=>status='Processed '+(i+1).toString()+'/'+lines.length.toString());
      }
      final report=utf8.encode(const ListToCsvConverter().convert(rows));
      archive.addFile(ArchiveFile('report.csv',report.length,report));
      final zip=ZipEncoder().encode(archive);
      if(mounted&&!cancel)await exportBytes(context,'qr-batch.zip',Uint8List.fromList(zip));
    }catch(_){if(mounted)setState(()=>status='Batch export failed');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Batch generator')),body:sheet(ListView(padding:const EdgeInsets.all(20),children:[const Text('Enter one payload per line. Up to 250 codes per job. Each successful PNG is decoded before export.'),const SizedBox(height:12),TextField(controller:input,maxLines:12,enabled:!busy,decoration:const InputDecoration(border:OutlineInputBorder(),hintText:'ITEM-001\nITEM-002')),const SizedBox(height:12),FilledButton(onPressed:busy?()=>setState(()=>cancel=true):run,child:Text(busy?'Cancel':'Generate ZIP')),Text(status)])));
}
class InventoryPage extends StatefulWidget{
  final VaultStore store;final Future<void> Function() onSave;
  const InventoryPage({super.key,required this.store,required this.onSave});
  @override State<InventoryPage> createState()=>_InventoryPageState();
}
class _InventoryPageState extends State<InventoryPage>{
  int quantity(String code)=>widget.store.movements.where((m)=>m['code']==code).fold(0,(a,m)=>a+(m['delta'] as int));
  Future<void> add()async{
    final name=await ask(context,'Product name');if(name==null||name.trim().isEmpty||!mounted)return;
    final code=await ask(context,'Barcode or SKU');if(code==null||code.trim().isEmpty||!mounted)return;
    if(widget.store.products.any((p)=>p['code']==code)){notice(context,'Product code already exists');return;}
    setState(()=>widget.store.products.add({'name':name,'code':code,'at':DateTime.now().toIso8601String()}));
    try{await widget.onSave();}catch(_){}
  }
  Future<void> move(String code,int sign)async{
    final input=await ask(context,sign==1?'Stock in quantity':'Stock out quantity');
    final n=int.tryParse(input??'');if(n==null||n<=0||n>1000000||!mounted)return;
    if(quantity(code)+n*sign<0){notice(context,'Insufficient stock');return;}
    setState(()=>widget.store.movements.add({'code':code,'delta':n*sign,'at':DateTime.now().toIso8601String()}));
    try{await widget.onSave();}catch(_){}
  }
  String csvSafe(String v)=>RegExp(r'^[=+\-@\t\r]').hasMatch(v)?"'"+v:v;
  @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Inventory')),body:sheet(ListView(padding:const EdgeInsets.all(20),children:[title(c,'Local inventory','Stock is calculated from recorded movements.'),Wrap(spacing:8,children:[FilledButton.icon(onPressed:add,icon:const Icon(Icons.add),label:const Text('Product')),OutlinedButton(onPressed:()async{final csv=const ListToCsvConverter().convert([['code','name','stock'],for(final p in widget.store.products)[csvSafe(p['code'] as String),csvSafe(p['name'] as String),quantity(p['code'] as String)]]);await exportBytes(c,'inventory.csv',Uint8List.fromList(utf8.encode(csv)));},child:const Text('Export CSV'))]),const SizedBox(height:12),for(final p in widget.store.products)panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(p['name'] as String,style:const TextStyle(fontWeight:FontWeight.bold)),Text(p['code'] as String),Text('Stock: '+quantity(p['code'] as String).toString()),Wrap(children:[TextButton(onPressed:()=>move(p['code'] as String,1),child:const Text('Stock in')),TextButton(onPressed:()=>move(p['code'] as String,-1),child:const Text('Stock out'))])]))])));
}
class DeveloperPage extends StatefulWidget{
  const DeveloperPage({super.key});
  @override State<DeveloperPage> createState()=>_DeveloperPageState();
}
class _DeveloperPageState extends State<DeveloperPage>{
  final input=TextEditingController();String output='';
  @override void dispose(){input.dispose();super.dispose();}
  void convert(String action){
    try{final s=input.text;setState(()=>output=switch(action){'GTIN'=>s+checkDigit(s),'CRC16'=>crc16(s).toRadixString(16).padLeft(4,'0').toUpperCase(),'Base64 encode'=>base64Encode(utf8.encode(s)),'Base64 decode'=>utf8.decode(base64Decode(s)),'URL encode'=>Uri.encodeComponent(s),'URL decode'=>Uri.decodeComponent(s),'JSON'=>const JsonEncoder.withIndent('  ').convert(jsonDecode(s)),_=>s});}
    catch(_){setState(()=>output='Invalid input for this operation');}
  }
  @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Developer utilities')),body:sheet(ListView(padding:const EdgeInsets.all(20),children:[TextField(controller:input,maxLines:6,decoration:const InputDecoration(border:OutlineInputBorder(),labelText:'Input')),const SizedBox(height:12),Wrap(spacing:8,children:[for(final a in ['GTIN','CRC16','Base64 encode','Base64 decode','URL encode','URL decode','JSON'])OutlinedButton(onPressed:()=>convert(a),child:Text(a))]),panel(SelectableText(output)),TextButton(onPressed:()async{if(!await confirm(c,'Copy output to the clipboard?'))return;await Clipboard.setData(ClipboardData(text:output));},child:const Text('Copy output'))])));
}

class LabelPage extends StatefulWidget{
  const LabelPage({super.key});
  @override State<LabelPage> createState()=>_LabelPageState();
}
class _LabelPageState extends State<LabelPage>{
  final input=TextEditingController();
  int rows=8,columns=3;bool busy=false,caption=true;
  BarcodeFormat format=BarcodeFormat.qrCode;
  String status='';
  @override void dispose(){input.dispose();super.dispose();}
  Future<void> make(bool print)async{
    final items=input.text.split('\n').where((v)=>v.trim().isNotEmpty).toList();
    if(items.isEmpty||items.length>500||items.any(sensitive)){setState(()=>status='Enter 1–500 non-sensitive labels');return;}
    setState((){busy=true;status='Encoding…';});
    try{
      final writer=BarcodeWriter(format);
      final issue=await writer.checkItems(items,encodeAll:true);
      if(issue!=null)throw const FormatException('At least one item cannot be encoded in this format');
      final sheet=BarcodeLabelSheet(columns:columns,rows:rows,caption:caption,writer:writer);
      final bytes=await sheet.pdf(items,onProgress:(done,total){if(mounted)setState(()=>status='Encoded $done / $total');});
      if(!mounted)return;
      if(print){await Printing.layoutPdf(onLayout:(_)=>bytes);}
      else {await exportBytes(context,'qr-labels.pdf',bytes);}
      if(mounted)setState(()=>status='Label document generated. Print at actual size.');
    }catch(_){if(mounted)setState(()=>status='Label creation failed. Check format, data and layout.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Label sheet studio')),body:sheet(ListView(padding:const EdgeInsets.all(20),children:[
    title(c,'Print professional labels','A4 vector PDF. Enter one code per label.'),
    TextField(controller:input,maxLines:8,enabled:!busy,decoration:const InputDecoration(border:OutlineInputBorder(),hintText:'SKU-0001\nSKU-0002')),
    DropdownButtonFormField<BarcodeFormat>(initialValue:format,isExpanded:true,decoration:const InputDecoration(labelText:'Barcode format'),items:BarcodeFormat.values.where((v)=>v.canWrite).map((v)=>DropdownMenuItem(value:v,child:Text(v.displayName))).toList(),onChanged:busy?null:(v)=>setState(()=>format=v!)),
    Text('Columns: $columns'),Slider(value:columns.toDouble(),min:1,max:5,divisions:4,onChanged:busy?null:(v)=>setState(()=>columns=v.round())),
    Text('Rows: $rows'),Slider(value:rows.toDouble(),min:2,max:12,divisions:10,onChanged:busy?null:(v)=>setState(()=>rows=v.round())),
    SwitchListTile(title:const Text('Include human-readable caption'),value:caption,onChanged:busy?null:(v)=>setState(()=>caption=v)),
    Wrap(spacing:10,children:[FilledButton(onPressed:busy?null:()=>make(false),child:const Text('Export vector PDF')),OutlinedButton(onPressed:busy?null:()=>make(true),child:const Text('Print'))]),Text(status),
  ])));
}
