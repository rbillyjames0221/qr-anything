import 'dart:convert';

class PayloadTemplate {
  final String name;
  final List<String> fields;
  const PayloadTemplate(this.name, this.fields);
}
const templates = <PayloadTemplate>[
  PayloadTemplate('Text', ['Text']),
  PayloadTemplate('Website', ['URL']),
  PayloadTemplate('Wi-Fi', ['SSID', 'Password', 'Security', 'Hidden (true/false)']),
  PayloadTemplate('Contact', ['First name', 'Last name', 'Phone', 'Email', 'Company', 'Job title', 'Website', 'Address', 'Notes']),
  PayloadTemplate('Email', ['Recipient', 'Subject', 'Body']),
  PayloadTemplate('Phone', ['Phone']),
  PayloadTemplate('SMS', ['Phone', 'Message']),
  PayloadTemplate('Location', ['Latitude', 'Longitude']),
  PayloadTemplate('Calendar', ['Title', 'Start (ISO 8601)', 'End (ISO 8601)', 'Location', 'Description']),
  PayloadTemplate('Social link', ['URL']),
  PayloadTemplate('JSON', ['JSON']),
  PayloadTemplate('GS1 Digital Link', ['GTIN', 'Lot', 'Serial']),
  PayloadTemplate('Payment (original)', ['Original provider payload']),
  PayloadTemplate('TOTP provisioning', ['Issuer', 'Account', 'Base32 secret']),
  PayloadTemplate('Raw', ['Payload']),
];
String wifiEscape(String s) => s.replaceAllMapped(RegExp(r'[\\;,:"]'), (m) => '\\'+m[0]!);
String vEscape(String s) => s.replaceAll('\\', '\\\\').replaceAll('\r\n','\n').replaceAll('\r','\n').replaceAll('\n', r'\n').replaceAll(';', r'\;').replaceAll(',', r'\,');
String stamp(DateTime value)=>value.toUtc().toIso8601String().split('.').first.replaceAll('-','').replaceAll(':','')+'Z';
String buildPayload(String type, Map<String,String> f) {
  String get(String key) => f[key] ?? '';
  String requiredField(String key) {
    final x=get(key); if(x.trim().isEmpty) throw FormatException('$key is required'); return x;
  }
  switch(type) {
    case 'Website':
    case 'Social link':
      final value=requiredField('URL');
      final uri=Uri.tryParse(value);
      if(uri==null || !['http','https'].contains(uri.scheme) || uri.host.isEmpty || uri.userInfo.isNotEmpty) throw const FormatException('Use a full HTTP(S) URL without embedded credentials');
      return value;
    case 'Wi-Fi':
      final sec=get('Security').isEmpty?'WPA':get('Security').toUpperCase();
      if(!['WPA','WEP','NOPASS','SAE'].contains(sec)) throw const FormatException('Security: WPA, WEP, SAE or nopass');
      final hidden=get('Hidden (true/false)').toLowerCase();
      if(hidden.isNotEmpty && hidden!='true' && hidden!='false') throw const FormatException('Hidden must be true or false');
      final pass=sec=='NOPASS'?'':requiredField('Password');
      return 'WIFI:T:'+(sec=='NOPASS'?'nopass':sec)+';S:'+wifiEscape(requiredField('SSID'))+';P:'+wifiEscape(pass)+';H:'+(hidden=='true').toString()+';;';
    case 'Contact':
      final first=get('First name'),last=get('Last name');
      if(first.isEmpty && last.isEmpty) throw const FormatException('Enter a name');
      return ['BEGIN:VCARD','VERSION:3.0','N:'+vEscape(last)+';'+vEscape(first)+';;;','FN:'+vEscape('$first $last'.trim()),if(get('Phone').isNotEmpty)'TEL:'+vEscape(get('Phone')),if(get('Email').isNotEmpty)'EMAIL:'+vEscape(get('Email')),if(get('Company').isNotEmpty)'ORG:'+vEscape(get('Company')),if(get('Job title').isNotEmpty)'TITLE:'+vEscape(get('Job title')),if(get('Website').isNotEmpty)'URL:'+vEscape(get('Website')),if(get('Address').isNotEmpty)'ADR:;;'+vEscape(get('Address'))+';;;;',if(get('Notes').isNotEmpty)'NOTE:'+vEscape(get('Notes')),'END:VCARD'].join('\r\n');
    case 'Email':
      return 'mailto:'+Uri.encodeComponent(requiredField('Recipient')).replaceAll('%40','@')+'?subject='+Uri.encodeComponent(get('Subject'))+'&body='+Uri.encodeComponent(get('Body'));
    case 'Phone': return 'tel:'+phone(requiredField('Phone'));
    case 'SMS': return 'SMSTO:'+phone(requiredField('Phone'))+':'+get('Message');
    case 'Location':
      final lat=double.parse(requiredField('Latitude')),lon=double.parse(requiredField('Longitude'));
      if(!lat.isFinite||!lon.isFinite||lat.abs()>90||lon.abs()>180) throw const FormatException('Coordinates out of range');
      return 'geo:$lat,$lon';
    case 'Calendar':
      final start=DateTime.parse(requiredField('Start (ISO 8601)')),end=DateTime.parse(requiredField('End (ISO 8601)'));
      if(!end.isAfter(start)) throw const FormatException('End must follow start');
      return ['BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//QR Anything//EN','BEGIN:VEVENT','UID:'+DateTime.now().microsecondsSinceEpoch.toString()+'@qr-anything.local','DTSTAMP:'+stamp(DateTime.now()),'DTSTART:'+stamp(start),'DTEND:'+stamp(end),'SUMMARY:'+vEscape(requiredField('Title')),'LOCATION:'+vEscape(get('Location')),'DESCRIPTION:'+vEscape(get('Description')),'END:VEVENT','END:VCALENDAR'].join('\r\n');
    case 'JSON': return jsonEncode(jsonDecode(requiredField('JSON')));
    case 'GS1 Digital Link':
      final gtin=requiredField('GTIN');
      if(!validGtin(gtin)) throw const FormatException('Invalid GTIN check digit or length');
      return 'https://id.gs1.org/01/'+gtin.padLeft(14,'0')+(get('Lot').isEmpty?'':'/10/'+Uri.encodeComponent(get('Lot')))+(get('Serial').isEmpty?'':'/21/'+Uri.encodeComponent(get('Serial')));
    case 'Payment (original)': return requiredField('Original provider payload');
    case 'TOTP provisioning':
      final secret=requiredField('Base32 secret').replaceAll(' ','').toUpperCase();
      if(!RegExp(r'^[A-Z2-7]+=*$').hasMatch(secret)) throw const FormatException('Invalid Base32 secret');
      final issuer=requiredField('Issuer'), account=requiredField('Account');
      return 'otpauth://totp/'+Uri.encodeComponent(issuer)+':'+Uri.encodeComponent(account)+'?secret=$secret&issuer='+Uri.encodeComponent(issuer);
    case 'Text': return requiredField('Text');
    default: return requiredField('Payload');
  }
}
String phone(String s) {
  final p=s.replaceAll(RegExp(r'[\s()-]'),'');
  if(!RegExp(r'^\+?[0-9]{3,20}$').hasMatch(p)) throw const FormatException('Invalid phone number'); return p;
}
String checkDigit(String s) {
  if(!RegExp(r'^[0-9]+$').hasMatch(s)) throw const FormatException('Digits only');
  final sum=s.split('').reversed.toList().asMap().entries.fold<int>(0,(a,e)=>a+int.parse(e.value)*(e.key.isEven?3:1));
  return ((10-sum%10)%10).toString();
}
bool validGtin(String s)=>[8,12,13,14].contains(s.length)&&RegExp(r'^[0-9]+$').hasMatch(s)&&checkDigit(s.substring(0,s.length-1))==s[s.length-1];
String classify(String s) {
  final a=s.trimLeft().toLowerCase();
  if(a.startsWith('wifi:'))return 'Wi-Fi';
  if(a.startsWith('otpauth:'))return 'Authentication secret';
  if(a.startsWith('000201')||a.startsWith('upi:')||a.startsWith('bitcoin:')||a.startsWith('lnbc'))return 'Payment';
  if(a.startsWith('begin:vcard')||a.startsWith('mecard:'))return 'Contact';
  if(a.startsWith('begin:vcalendar')||a.startsWith('begin:vevent'))return 'Calendar';
  if(a.startsWith('mailto:'))return 'Email';
  if(a.startsWith('tel:'))return 'Phone';
  if(a.startsWith('sms:')||a.startsWith('smsto:'))return 'SMS';
  if(a.startsWith('geo:'))return 'Location';
  if(a.startsWith('https:')||a.startsWith('http:'))return 'Website';
  return 'Text / raw';
}
bool sensitive(String s)=>['Wi-Fi','Authentication secret','Payment','Contact'].contains(classify(s));
List<String> warnings(String s) {
  final out=<String>[];
  if(sensitive(s))out.add('Sensitive content: only save or share intentionally.');
  final uri=Uri.tryParse(s.trim());
  if(uri!=null&&uri.hasScheme) {
    if(uri.scheme=='http')out.add('Unencrypted HTTP.');
    if(uri.userInfo.isNotEmpty)out.add('URL contains embedded credentials.');
    if(uri.host.contains('xn--'))out.add('Internationalized domain: inspect its spelling.');
    if(['bit.ly','t.co','tinyurl.com','goo.gl'].contains(uri.host.toLowerCase()))out.add('Shortened URL; final destination is unknown offline.');
    if(!['http','https','mailto','tel','sms','smsto','geo','wifi','otpauth','upi','bitcoin'].contains(uri.scheme))out.add('Unknown scheme: treated as plain text.');
  }
  return out;
}
int crc16(String s) {
  var crc=0xffff;
  for(final b in utf8.encode(s)){crc^=b<<8;for(var i=0;i<8;i++){crc=(crc&0x8000)!=0?((crc<<1)^0x1021)&0xffff:(crc<<1)&0xffff;}}
  return crc;
}
Map<String,String> inspectEmv(String s) {
  final map=<String,String>{}; var i=0;
  while(i<s.length) {
    if(i+4>s.length)throw const FormatException('Truncated TLV header');
    final tag=s.substring(i,i+2),len=int.tryParse(s.substring(i+2,i+4));
    if(!RegExp(r'^\d{2}$').hasMatch(tag)||len==null||i+4+len>s.length||map.containsKey(tag))throw const FormatException('Invalid TLV');
    map[tag]=s.substring(i+4,i+4+len);i+=4+len;
  }
  if(!s.endsWith('6304'+(map['63']??''))||map['63']?.length!=4)throw const FormatException('Missing final CRC');
  map['CRC validity']=crc16(s.substring(0,s.length-4)).toRadixString(16).padLeft(4,'0').toUpperCase()==map['63']?.toUpperCase()?'Valid checksum only':'Invalid checksum';
  return map;
}
