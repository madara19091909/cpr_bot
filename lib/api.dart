import 'dart:convert';
import 'package:http/http.dart' as http;

class Api {
  static const key = String.fromEnvironment('FIREBASE_API_KEY');
  static const url = String.fromEnvironment('FIREBASE_DB_URL');
  String uid = '', token = '', refresh = '';
  DateTime expires = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void>? renewing;
  bool get configured => key.isNotEmpty && url.startsWith('https://');
  Future<dynamic> decode(Future<http.Response> request) async {
    final r = await request.timeout(const Duration(seconds: 15));
    final data = jsonDecode(r.body);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      final error = data is Map ? data['error'] : null;
      throw Exception(error is Map ? error['message'] : error ?? 'HTTP ${r.statusCode}');
    }
    return data;
  }
  Future<void> login(String email, String password, bool create) async {
    if (!configured) throw Exception('Firebase غير مهيأ');
    final action = create ? 'signUp' : 'signInWithPassword';
    final d = await decode(http.post(Uri.https('identitytoolkit.googleapis.com','/v1/accounts:$action',{'key':key}),headers:{'Content-Type':'application/json'},body:jsonEncode({'email':email,'password':password,'returnSecureToken':true})));
    uid=d['localId']; token=d['idToken']; refresh=d['refreshToken']; expires=DateTime.now().add(Duration(seconds:int.parse(d['expiresIn'])-90));
  }
  Future<void> ensure() async {
    if (token.isEmpty) throw Exception('سجل الدخول أولاً');
    if (DateTime.now().isBefore(expires)) return;
    if (renewing != null) return renewing!;
    renewing = () async {
      final d=await decode(http.post(Uri.https('securetoken.googleapis.com','/v1/token',{'key':key}),body:{'grant_type':'refresh_token','refresh_token':refresh}));
      token=d['id_token']; refresh=d['refresh_token']; expires=DateTime.now().add(Duration(seconds:int.parse(d['expires_in'])-90));
    }();
    try {await renewing;} finally {renewing=null;}
  }
  Future<dynamic> db(String path,{String method='GET',Object? data,Map<String,String> query=const {}}) async {
    await ensure();
    final uri=Uri.parse('${url.replaceFirst(RegExp(r'/$'),'')}/cpr/$path.json').replace(queryParameters:{...query,'auth':token});
    final req=http.Request(method,uri)..headers['Content-Type']='application/json';
    if(method=='PUT'||method=='POST'||method=='PATCH') req.body=jsonEncode(data);
    return decode(http.Response.fromStream(await req.send().timeout(const Duration(seconds:15))));
  }
  void logout(){uid='';token='';refresh='';expires=DateTime.fromMillisecondsSinceEpoch(0);}
}
