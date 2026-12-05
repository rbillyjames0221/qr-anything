import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

class VaultStore {
  final _secure=const FlutterSecureStorage();
  final _cipher=AesGcm.with256bits();
  late File _file;
  late SecretKey _key;
  final List<Map<String,dynamic>> records=[];
  final List<Map<String,dynamic>> products=[];
  final List<Map<String,dynamic>> movements=[];
  bool history=true;
  bool dark=false;
  bool lockEnabled=false;
  Future<void> init() async {
    final dir=await getApplicationSupportDirectory();
    await dir.create(recursive:true);
    _file=File(dir.path+'/vault-v1.enc');
    var key=await _secure.read(key:'qr-anything-vault-v1');
    if(key==null){
      if(await _file.exists())throw StateError('Vault key missing; existing data was not overwritten.');
      key=base64Encode(await (await _cipher.newSecretKey()).extractBytes());
      await _secure.write(key:'qr-anything-vault-v1',value:key);
    }
    _key=SecretKey(base64Decode(key));
    if(await _file.exists())_load(await _decrypt(await _file.readAsBytes(),_key));
  }
  Map<String,dynamic> snapshot()=>{'version':1,'records':records,'products':products,'movements':movements,'history':history,'dark':dark,'lockEnabled':lockEnabled};
  void _load(Map<String,dynamic> data){
    if(data['version']!=1)throw const FormatException('Unsupported vault version');
    List<Map<String,dynamic>> list(String k)=>(data[k] as List).map((x)=>Map<String,dynamic>.from(x as Map)).toList();
    final r=list('records'),p=list('products'),m=list('movements');
    records..clear()..addAll(r);products..clear()..addAll(p);movements..clear()..addAll(m);
    history=data['history']!=false;dark=data['dark']==true;lockEnabled=data['lockEnabled']==true;
  }
  Future<Uint8List> _encrypt(Map<String,dynamic> data,SecretKey key)async{
    final box=await _cipher.encrypt(utf8.encode(jsonEncode(data)),secretKey:key);
    return Uint8List.fromList(box.concatenation());
  }
  Future<Map<String,dynamic>> _decrypt(List<int> bytes,SecretKey key)async{
    if(bytes.length<28||bytes.length>64*1024*1024)throw const FormatException('Invalid vault size');
    final box=SecretBox.fromConcatenation(bytes,nonceLength:12,macLength:16);
    return Map<String,dynamic>.from(jsonDecode(utf8.decode(await _cipher.decrypt(box,secretKey:key))) as Map);
  }
  Future<void> _queue=Future.value();
  Future<void> save(){
    final data=Map<String,dynamic>.from(jsonDecode(jsonEncode(snapshot())) as Map);
    final next=_queue.catchError((Object _){ }).then((_)async{
      final temp=File(_file.path+'.tmp');
      await temp.writeAsBytes(await _encrypt(data,_key),flush:true);
      await temp.rename(_file.path);
    });
    _queue=next;return next;
  }
  Future<SecretKey> _backupKey(String password,List<int> salt)=>Pbkdf2(macAlgorithm:Hmac.sha256(),iterations:600000,bits:256).deriveKeyFromPassword(password:password,nonce:salt);
  Future<Uint8List> backup(String password)async{
    if(password.length<12)throw const FormatException('Use at least 12 characters');
    final salt=await (await _cipher.newSecretKey()).extractBytes();
    final key=await _backupKey(password,salt);
    return Uint8List.fromList([...ascii.encode('QRA1'),...salt,...await _encrypt(snapshot(),key)]);
  }
  Future<void> restore(Uint8List bytes,String password)async{
    if(bytes.length<64||ascii.decode(bytes.sublist(0,4))!='QRA1')throw const FormatException('Invalid backup');
    final data=await _decrypt(bytes.sublist(36),await _backupKey(password,bytes.sublist(4,36)));
    final currentLock=lockEnabled;_load(data);lockEnabled=currentLock;await save();
  }
}
