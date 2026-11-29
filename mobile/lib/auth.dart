import 'dart:convert';
import 'agri_design.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthFailure implements Exception {
  final int code;
  const AuthFailure(this.code);
  @override
  String toString() => switch (code) {
    400 => 'Check the fields and try again.',
    401 => 'Incorrect credentials or session expired. Sign in again.',
    403 => 'Officer access is required.',
    409 => 'That username already exists.',
    _ => 'Server error ($code). Check the backend.',
  };
}

class AuthSession {
  final String endpoint, token, username, name, role;
  final int id;
  const AuthSession({required this.endpoint, required this.token,
    required this.id, required this.username, required this.name, required this.role});
  factory AuthSession.fromJson(String endpoint, Map<String,dynamic> data) =>
    AuthSession(endpoint:endpoint, token:data['token'] as String,
      id:(data['id'] as num).toInt(), username:data['username'] as String,
      name:data['name'] as String, role:data['role'] as String);
  bool get officer => role == 'OFFICER';
  String get preferencePrefix => 'account:$endpoint:$id:';
  Future<Map<String,dynamic>> get(String path) => apiJson(endpoint, path, 'GET', token:token);
  Future<Map<String,dynamic>> put(String path, Map<String,dynamic> body) =>
    apiJson(endpoint, path, 'PUT', token:token, body:body);
}

Future<Map<String,dynamic>> apiJson(String endpoint, String path, String method,
    {String? token, Map<String,dynamic>? body}) async {
  final request=http.Request(method, Uri.parse('$endpoint$path'));
  request.followRedirects=false;
  request.headers['Accept']='application/json';
  if(token!=null) request.headers['Authorization']='Bearer $token';
  if(body!=null) {
    request.headers['Content-Type']='application/json';
    request.body=jsonEncode(body);
  }
  final client=http.Client();
  try {
    final response=await http.Response.fromStream(await client.send(request)
        .timeout(const Duration(seconds:20))).timeout(const Duration(seconds:20));
    if(response.statusCode<200 || response.statusCode>=300) throw AuthFailure(response.statusCode);
    if(response.body.isEmpty) return {};
    return Map<String,dynamic>.from(jsonDecode(utf8.decode(response.bodyBytes)) as Map);
  } finally { client.close(); }
}

String validateEndpoint(String input) {
  final uri=Uri.tryParse(input.trim());
  if(uri==null || !['http','https'].contains(uri.scheme) || uri.host.isEmpty ||
      uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment ||
      (uri.path.isNotEmpty && uri.path!='/')) {
    throw const FormatException('Use a backend URL such as http://10.0.2.2:8080');
  }
  // The bundled backend is a local development server, not a public web service.
  if(uri.scheme=='http') {
    final h=uri.host;
    final octets=h.split('.').map(int.tryParse).toList();
    final literalIp=octets.length==4 && octets.every((n)=>n!=null&&n>=0&&n<=255);
    final privateHost=h=='localhost' || (literalIp && (
      octets[0]==127 || octets[0]==10 ||
      (octets[0]==192 && octets[1]==168) ||
      (octets[0]==172 && octets[1]! >= 16 && octets[1]! <= 31)));
    if(!privateHost) throw const FormatException('Use a local emulator/LAN backend or HTTPS.');
  }
  return uri.origin;
}

class AuthGate extends StatefulWidget {
  final SharedPreferences prefs;
  final Widget Function(AuthSession session, VoidCallback signOut) farmerBuilder;
  const AuthGate({super.key, required this.prefs, required this.farmerBuilder});
  @override
  State<AuthGate> createState()=>_AuthGateState();
}
class _AuthGateState extends State<AuthGate> {
  AuthSession? session;
  void signOut() {
    final old=session;
    if(old==null)return;
    // Clear the in-memory token immediately, and revoke it on the server.
    setState(()=>session=null);
    apiJson(old.endpoint,'/api/auth/logout','POST',token:old.token).catchError((Object e) => <String,dynamic>{});
  }
  @override
  Widget build(BuildContext context) {
    final current=session;
    if(current==null) return LoginScreen(prefs:widget.prefs,onLogin:(s)=>setState(()=>session=s));
    if(current.officer) return OfficerDashboard(key:ValueKey(current.token),session:current,signOut:signOut);
    return KeyedSubtree(key:ValueKey(current.token),child:widget.farmerBuilder(current,signOut));
  }
}

class LoginScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final ValueChanged<AuthSession> onLogin;
  const LoginScreen({super.key,required this.prefs,required this.onLogin});
  @override
  State<LoginScreen> createState()=>_LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController endpoint;
  final username=TextEditingController(), password=TextEditingController(), name=TextEditingController();
  bool register=false,busy=false,obscure=true,si=false;
  String error='';
  String tr(String en,String sinhala)=>si?sinhala:en;
  @override
  void initState(){
    super.initState();
    endpoint=TextEditingController(text:widget.prefs.getString('endpoint')??'http://10.0.2.2:8080');
    si=widget.prefs.getBool('sinhala')??false;
  }
  @override
  void dispose(){endpoint.dispose();username.dispose();password.dispose();name.dispose();super.dispose();}
  Future<void> submit() async {
    if(busy)return;
    final user=username.text.trim();
    if(!RegExp(r'^[a-zA-Z0-9._-]{3,40}$').hasMatch(user) ||
        password.text.isEmpty || password.text.length>128 ||
        (register && (name.text.trim().isEmpty || name.text.trim().length>80 || password.text.length<12))){
      setState(()=>error=register?'Enter a display name, username (3–40 characters) and a test password of 12–128 characters.':'Enter your username and password.');
      return;
    }
    setState((){busy=true;error='';});
    try {
      final base=validateEndpoint(endpoint.text);
      final data=await apiJson(base,register?'/api/auth/register':'/api/auth/login','POST',
        body:{'username':user,'password':password.text,if(register)'name':name.text.trim()});
      final session=AuthSession.fromJson(base,data);
      if(!['FARMER','OFFICER'].contains(session.role)) throw const FormatException('Unexpected role');
      await widget.prefs.setString('endpoint',base);
      await widget.prefs.setBool('sinhala',si);
      if(mounted)widget.onLogin(session);
    } on AuthFailure catch(e) {
      if(mounted)setState(()=>error=e.toString());
    } on FormatException catch(e) {
      if(mounted)setState(()=>error=e.message);
    } catch(e){
      if(mounted)setState(()=>error='Cannot reach AgriSense backend. Start Spring Boot and check the server URL.');
    } finally {
      if(mounted)setState(()=>busy=false);
    }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(20,12,20,26),
      child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:460),
        child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Row(mainAxisAlignment:MainAxisAlignment.end,children:[
            OutlinedButton.icon(onPressed:busy?null:()=>setState(()=>si=!si),
              icon:const Icon(Icons.language,size:18),label:Text(si?'English':'සිංහල')),
          ]),
          const SizedBox(height:12),
          Container(clipBehavior:Clip.antiAlias,
            decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[agriForest,Color(0xff287953)]),
              borderRadius:BorderRadius.circular(26)),
            child:Stack(children:[
              const Positioned.fill(child:AgriFieldPattern()),
              Padding(padding:const EdgeInsets.all(25),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                const AgriMark(size:64,light:true),const SizedBox(height:17),
                const Text('AgriSense LK',style:TextStyle(fontSize:31,color:Colors.white,fontWeight:FontWeight.w800,letterSpacing:-.8)),
                const SizedBox(height:7),
                Text(tr('Smarter farming. Healthier crops.','සුහුරු ගොවිතැන. නිරෝගී බෝග.'),style:const TextStyle(color:agriLime,fontSize:14,fontWeight:FontWeight.w600)),
                const SizedBox(height:5),
                Text(tr('AI crop health • Farm management','AI බෝග සෞඛ්‍යය • ගොවිපළ කළමනාකරණය'),style:const TextStyle(color:Color(0xffD6E9DB),fontSize:12)),
              ])),
            ])),
          const SizedBox(height:16),
          Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:Colors.white,border:Border.all(color:agriLine),borderRadius:BorderRadius.circular(24)),
            child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Text(register?tr('Create a farmer account','ගොවි ගිණුමක් සාදන්න'):tr('Welcome back','නැවත සාදරයෙන් පිළිගනිමු'),style:const TextStyle(fontSize:24,fontWeight:FontWeight.w800,letterSpacing:-.4)),
              const SizedBox(height:6),
              Text(register?tr('Start managing your crops.','ඔබේ බෝග කළමනාකරණය ආරම්භ කරන්න.'):tr('Sign in to your farming workspace.','ඔබේ ගොවිපළ ගිණුමට පිවිසෙන්න.'),style:const TextStyle(color:agriMuted,fontSize:13)),
              const SizedBox(height:22),
              if(register)...[
                TextField(controller:name,enabled:!busy,decoration:InputDecoration(labelText:tr('Display name','නම'),prefixIcon:const Icon(Icons.person_outline))),
                const SizedBox(height:12),
              ],
              TextField(controller:username,enabled:!busy,autocorrect:false,textInputAction:TextInputAction.next,
                decoration:InputDecoration(labelText:tr('Username','පරිශීලක නාමය'),prefixIcon:const Icon(Icons.account_circle_outlined))),
              const SizedBox(height:12),
              TextField(controller:password,enabled:!busy,obscureText:obscure,autocorrect:false,enableSuggestions:false,
                decoration:InputDecoration(labelText:tr('Password','මුරපදය'),prefixIcon:const Icon(Icons.lock_outline),suffixIcon:IconButton(
                  tooltip:obscure?'Show password':'Hide password',onPressed:()=>setState(()=>obscure=!obscure),
                  icon:Icon(obscure?Icons.visibility_outlined:Icons.visibility_off_outlined)))),
              if(register)const Padding(padding:EdgeInsets.only(top:6),child:Text('Use a unique test password with at least 12 characters.',style:TextStyle(fontSize:12,color:agriMuted))),
              const SizedBox(height:16),
              if(error.isNotEmpty)Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xffFFF0ED),borderRadius:BorderRadius.circular(12)),
                child:Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error,fontSize:13))),
              FilledButton.icon(onPressed:busy?null:submit,
                icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.arrow_forward_rounded),
                label:Text(register?tr('Create account','ගිණුම සාදන්න'):tr('Sign in','පිවිසෙන්න'))),
              TextButton(onPressed:busy?null:()=>setState((){register=!register;error='';}),
                child:Text(register?tr('Already have an account? Sign in','ගිණුමක් තිබේද? පිවිසෙන්න'):tr('New farmer? Register','නව ගොවියෙකුද? ලියාපදිංචි වන්න'))),
              const Divider(),
              const Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Icon(Icons.verified_user_outlined,color:agriGreen,size:20),SizedBox(width:9),
                Expanded(child:Text('Officers sign in with a pre-created officer account. Public registration is for farmers only.',style:TextStyle(color:agriMuted,fontSize:12,height:1.4))),
              ]),
            ])),
          const SizedBox(height:14),
          Container(decoration:BoxDecoration(border:Border.all(color:agriLine),color:Colors.white,borderRadius:BorderRadius.circular(20)),
            child:ExpansionTile(initiallyExpanded:false,shape:const Border(),collapsedShape:const Border(),
              leading:const AgriIconTile(icon:Icons.dns_outlined,size:36),
              title:const Text('Connection settings',style:TextStyle(fontSize:14,fontWeight:FontWeight.w700)),
              subtitle:const Text('Backend URL',style:TextStyle(fontSize:12,color:agriMuted)),
              childrenPadding:const EdgeInsets.fromLTRB(16,0,16,16),children:[
                TextField(controller:endpoint,enabled:!busy,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'Backend URL')),
              ])),
          const SizedBox(height:14),
          const Text('Local demonstration • Use test accounts and keep the server private.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:agriMuted)),
        ]))))));
}

class OfficerDashboard extends StatefulWidget {
  final AuthSession session;
  final VoidCallback signOut;
  const OfficerDashboard({super.key,required this.session,required this.signOut});
  @override
  State<OfficerDashboard> createState()=>_OfficerDashboardState();
}
class _OfficerDashboardState extends State<OfficerDashboard> {
  final en=TextEditingController(),si=TextEditingController();
  Map<String,dynamic>? data;
  String error='';
  bool busy=false;
  @override
  void initState(){super.initState();refresh();}
  @override
  void dispose(){en.dispose();si.dispose();super.dispose();}
  void fail(Object e){
    if(!mounted)return;
    setState(()=>error=e is AuthFailure?e.toString():'Could not connect to the backend. Try again.');
    if(e is AuthFailure && e.code==401)widget.signOut();
  }
  Future<void> refresh() async {
    if(busy)return;
    setState((){busy=true;error='';});
    try {
      final result=await widget.session.get('/api/officer/dashboard');
      if(!mounted)return;
      final g=result['guidance'] as Map;
      setState((){data=result;en.text=g['en'].toString();si.text=g['si'].toString();});
    }catch(e){fail(e);}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> save() async {
    if(busy)return;
    if(en.text.trim().isEmpty||si.text.trim().isEmpty||en.text.length>2000||si.text.length>2000){
      setState(()=>error='Enter both guidance messages, up to 2000 characters each.');
      return;
    }
    setState((){busy=true;error='';});
    try {
      await widget.session.put('/api/officer/guidance',{'en':en.text.trim(),'si':si.text.trim()});
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Guidance published to farmer accounts.')));
    }catch(e){fail(e);}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Widget section(String title,List<Widget> children)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(bottom:14),
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22),side:const BorderSide(color:agriLine)),
    child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,letterSpacing:-.2)),const SizedBox(height:12),...children])));
  String percent(dynamic confidence)=>confidence is num?'${(confidence*100).toStringAsFixed(1)}%':'—';
  Widget officerStat(IconData icon,String label,String count)=>Expanded(child:section(label,[
    AgriIconTile(icon:icon,size:40),
    const SizedBox(height:8),
    Text(count,style:const TextStyle(fontSize:30,fontWeight:FontWeight.w800,letterSpacing:-.7)),
  ]));
  @override
  Widget build(BuildContext context){
    final current=data;
    final trends=(current?['trends'] as List?)??[];
    final recent=(current?['recent'] as List?)??[];
    final total=(current?['detections'] as num?)?.toDouble()??0;
    return Scaffold(
      appBar:AppBar(title:const Row(children:[AgriMark(size:36),SizedBox(width:10),Flexible(child:Text('Officer dashboard',overflow:TextOverflow.ellipsis,style:TextStyle(fontWeight:FontWeight.w800,fontSize:19)))]),actions:[
        IconButton(onPressed:busy?null:refresh,tooltip:'Refresh',icon:const Icon(Icons.refresh)),
        IconButton(onPressed:widget.signOut,tooltip:'Sign out',icon:const Icon(Icons.logout))]),
      body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),child:ListView(padding:const EdgeInsets.fromLTRB(18,12,18,26),children:[
        Container(clipBehavior:Clip.antiAlias,margin:const EdgeInsets.only(bottom:16),
          decoration:BoxDecoration(gradient:const LinearGradient(colors:[agriForest,Color(0xff287953)]),borderRadius:BorderRadius.circular(25)),
          child:Stack(children:[const Positioned.fill(child:AgriFieldPattern()),Padding(padding:const EdgeInsets.all(22),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Row(children:[Icon(Icons.verified_user_outlined,color:agriLime,size:19),SizedBox(width:8),Text('OFFICER WORKSPACE',style:TextStyle(color:agriLime,fontSize:10,fontWeight:FontWeight.w800,letterSpacing:1.1))]),
              const SizedBox(height:12),
              Text('Welcome, ${widget.session.name}',style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w800)),
              const SizedBox(height:8),const Text('Manage guidance and review crop health trends.',style:TextStyle(color:Color(0xffD6E9DB),fontSize:13)),
            ]))])),
        if(busy)const Padding(padding:EdgeInsets.only(bottom:12),child:LinearProgressIndicator()),
        if(error.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error))),
        if(current!=null)...[
          const Text('Database overview',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
          const SizedBox(height:10),
          Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            officerStat(Icons.people_outline,'Farmers','${current['farmers']}'),
            const SizedBox(width:10),
            officerStat(Icons.document_scanner_outlined,'AI scans','${current['detections']}'),
          ]),
          section('Detection trends',[
            const Text('Logged model predictions, not confirmed diagnoses. Includes new account-linked AI scans only.',style:TextStyle(color:agriMuted,fontSize:12,height:1.4)),
            if(trends.isEmpty)const AgriEmpty(icon:Icons.bar_chart,title:'No AI scans yet',subtitle:'Real farmer scans will appear here.'),
            for(final row in trends)Padding(padding:const EdgeInsets.only(top:16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Row(children:[
                Expanded(child:Text('${row['label']}',style:const TextStyle(fontWeight:FontWeight.w700))),
                const SizedBox(width:10),
                Text('${row['count']}',style:const TextStyle(fontWeight:FontWeight.w800,color:agriForest)),
              ]),
              Text('${row['crop']}',style:const TextStyle(color:agriMuted,fontSize:12)),
              const SizedBox(height:7),
              ClipRRect(borderRadius:BorderRadius.circular(10),child:LinearProgressIndicator(minHeight:7,
                value:total>0&&row['count'] is num?((row['count'] as num)/total).clamp(0.0,1.0).toDouble():0)),
            ])),
          ]),
          section('Recent AI scans',[
            if(recent.isEmpty)const AgriEmpty(icon:Icons.history,title:'No account-linked scans yet',subtitle:'Recent recorded AI predictions will appear here.'),
            for(final row in recent)ListTile(contentPadding:EdgeInsets.zero,
              leading:const AgriIconTile(icon:Icons.eco_outlined),
              title:Text('${row['crop']} • ${row['label']}',style:const TextStyle(fontWeight:FontWeight.w700)),
              subtitle:Text('${row['created_at']}',style:const TextStyle(fontSize:11,color:agriMuted)),
              trailing:Text(percent(row['confidence']),style:const TextStyle(fontWeight:FontWeight.w700,color:agriForest))),
          ]),
          section('Manage general farmer guidance',[
            const Text('This message appears on the farmer home page. It does not change the AI or disease-specific recommendations.',style:TextStyle(fontSize:13,color:agriMuted,height:1.4)),
            const SizedBox(height:12),
            TextField(controller:en,enabled:!busy,maxLines:4,maxLength:2000,decoration:const InputDecoration(labelText:'English guidance')),
            const SizedBox(height:12),
            TextField(controller:si,enabled:!busy,maxLines:4,maxLength:2000,decoration:const InputDecoration(labelText:'Sinhala guidance')),
            FilledButton.icon(onPressed:busy?null:save,icon:const Icon(Icons.save_outlined),label:const Text('Publish guidance')),
          ]),
        ]else if(!busy)OutlinedButton(onPressed:refresh,child:const Text('Retry')),
      ])))));
  }
}
