import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'disease_guidance.dart';
import 'auth.dart';
import 'farm_sync.dart';
import 'agri_design.dart';
import 'agri_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(AgriSense(prefs: prefs));
}

const forest = agriForest;
const lime = agriLime;
const soil = agriCanvas;
const cropTypes = ['Tomato', 'Rice', 'Potato', 'Chilli'];
const locations = {
  'Colombo': [6.9271, 79.8612], 'Gampaha': [7.0873, 80.0144],
  'Kandy': [7.2906, 80.6337], 'Galle': [6.0535, 80.2210],
  'Matara': [5.9549, 80.5550], 'Anuradhapura': [8.3114, 80.4037],
  'Kurunegala': [7.4863, 80.3623], 'Jaffna': [9.6615, 80.0255],
  'Badulla': [6.9934, 81.0550], 'Nuwara Eliya': [6.9497, 80.7891],
  'Ratnapura': [6.7056, 80.3847], 'Kalutara': [6.5854, 79.9607],
  'Matale': [7.4675, 80.6234], 'Hambantota': [6.1241, 81.1185],
  'Kilinochchi': [9.3803, 80.3770], 'Mannar': [8.9810, 79.9044],
  'Vavuniya': [8.7514, 80.4971], 'Mullaitivu': [9.2671, 80.8128],
  'Batticaloa': [7.7249, 81.6960], 'Ampara': [7.2912, 81.6724],
  'Trincomalee': [8.5874, 81.2152], 'Puttalam': [8.0362, 79.8283],
  'Polonnaruwa': [7.9403, 81.0188], 'Monaragala': [6.8728, 81.3507],
  'Kegalle': [7.2513, 80.3464],
};

class AgriSense extends StatelessWidget {
  final SharedPreferences prefs;
  final bool fetchWeatherOnStart;
  const AgriSense({super.key, required this.prefs, this.fetchWeatherOnStart=true});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'AgriSense LK',
    theme:agriTheme(),
    home:AgriSplash(enabled:fetchWeatherOnStart,child:AuthGate(prefs:prefs,farmerBuilder:(session,signOut)=>FarmShell(
      prefs:prefs, fetchWeatherOnStart:fetchWeatherOnStart, session:session, signOut:signOut))));
}

class FarmShell extends StatefulWidget {
  final SharedPreferences prefs;
  final bool fetchWeatherOnStart;
  final AuthSession session;
  final VoidCallback signOut;
  const FarmShell({super.key,required this.prefs, required this.fetchWeatherOnStart,
    required this.session, required this.signOut});
  @override
  State<FarmShell> createState()=>_FarmShellState();
}
class _FarmShellState extends State<FarmShell> {
  int tab=0;
  bool si=false, searching=false, loadingWeather=false, demoMode=true;
  String farmer='Farmer', district='Colombo', crop='Tomato', sample='Healthy leaf', endpoint='http://10.0.2.2:8080';
  String guidance='Keep a record of visible symptoms and consult your local agriculture officer for confirmation.';
  String guidanceSi='පත්‍රයේ ලක්ෂණ සටහන් කර තහවුරු කිරීම සඳහා කෘෂිකර්ම නිලධාරියෙකුගෙන් උපදෙස් ලබා ගන්න.';
  String weatherError='';
  String guidanceError='';
  bool loadingGuidance=false;
  String accountKey(String key)=>widget.session.preferencePrefix+key;
  // Notification state is scoped to the signed-in account, not shared by farmers.
  bool inboxOpen=false, noticeGuidanceLoaded=false, refreshingNotices=false;
  String? noticeWeatherDistrict;
  Set<String> readNoticeIds=<String>{};
  Timer? noticeClock;
  String noticeClockDay='';
  String get noticeReadKey=>accountKey('notification_read_v1');

  List<AgriNotice> get farmNotices=>buildFarmNotices(
    today:today(),district:district,weather:weather,
    currentDistrictWeather:noticeWeatherDistrict==district&&!loadingWeather,
    tasks:tasks,records:records,
    guidanceLoaded:noticeGuidanceLoaded,guidanceEn:guidance,guidanceSi:guidanceSi,
  );

  int get unreadNoticeCount=>farmNotices.where((n)=>!readNoticeIds.contains(n.id)).length;

  Future<void> markNoticesRead(Iterable<AgriNotice> entries) async {
    if(!mounted)return;
    final updated=updateReadNoticeIds(readNoticeIds,entries);
    setState(()=>readNoticeIds=updated.toSet());
    try{
      if(!(await widget.prefs.setStringList(noticeReadKey,updated))){
        throw StateError('Notification read status could not be saved');
      }
    }catch(_){
      if(mounted)toast(tr('Read status saved for this session only.','මෙම සැසිය සඳහා පමණක් කියවූ තත්ත්වය සුරකින ලදී.'));
    }
  }

  Future<void> refreshNotices() async {
    if(!mounted||refreshingNotices)return;
    setState(()=>refreshingNotices=true);
    try{
      await Future.wait<void>([
        loadGuidance(),
        loadWeather(),
        if(!farmConflict&&!farmPending&&!farmSyncBusy)
          syncFarm().then<void>((_){}),
      ]);
    }finally{
      if(mounted)setState(()=>refreshingNotices=false);
    }
  }

  void toggleInbox(){
    setState(()=>inboxOpen=!inboxOpen);
    if(inboxOpen)refreshNotices();
  }

  IconData noticeIcon(AgriNoticeKind kind){
    switch(kind){
      case AgriNoticeKind.weather:return Icons.cloud_outlined;
      case AgriNoticeKind.task:return Icons.event_available;
      case AgriNoticeKind.guidance:return Icons.support_agent;
      case AgriNoticeKind.followUp:return Icons.assignment_outlined;
    }
  }

  Color noticeTint(AgriNoticeKind kind){
    switch(kind){
      case AgriNoticeKind.weather:return const Color(0xff9A600B);
      case AgriNoticeKind.task:return agriGreen;
      case AgriNoticeKind.guidance:return const Color(0xff245BA3);
      case AgriNoticeKind.followUp:return const Color(0xff76529A);
    }
  }

  Widget notificationBell(){
    final count=unreadNoticeCount;
    final tooltip=tr('Notifications','දැනුම්දීම්');
    return IconButton(
      onPressed:toggleInbox,
      tooltip:count==0?tooltip:'$tooltip ($count)',
      icon:Stack(clipBehavior:Clip.none,children:[
        Icon(inboxOpen?Icons.notifications:Icons.notifications_outlined),
        if(count>0)Positioned(right:-9,top:-7,child:Container(
          constraints:const BoxConstraints(minWidth:18,minHeight:18),
          padding:const EdgeInsets.symmetric(horizontal:4,vertical:2),
          decoration:BoxDecoration(color:agriGreen,borderRadius:BorderRadius.circular(16),
            border:Border.all(color:agriCanvas,width:1.5)),
          child:Text(count>99?'99+':'$count',textAlign:TextAlign.center,
            style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w800)))),
      ]),
    );
  }

  Widget notificationPage(){
    final entries=farmNotices;
    final unread=entries.where((entry)=>!readNoticeIds.contains(entry.id)).length;
    // Unread items first, then preserve category order.
    final ordered=[...entries.where((entry)=>!readNoticeIds.contains(entry.id)),
      ...entries.where((entry)=>readNoticeIds.contains(entry.id))];
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      heading(tr('Notifications','දැනුම්දීම්'),tr('Weather, farm reminders and officer updates','කාලගුණය, ගොවි කාර්ය සහ නිලධාරී උපදෙස්')),
      Container(margin:const EdgeInsets.only(bottom:16),padding:const EdgeInsets.all(20),
        decoration:BoxDecoration(gradient:const LinearGradient(colors:[agriForest,Color(0xff287953)]),
          borderRadius:BorderRadius.circular(24)),
        child:Row(children:[
          const AgriMark(size:50,light:true),const SizedBox(width:13),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(tr('$unread unread','$unread නොකියවූ'),style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w800)),
            Text(tr('${entries.length} active notifications','සක්‍රීය දැනුම්දීම් ${entries.length}'),style:const TextStyle(color:agriLime,fontSize:12)),
          ])),
          IconButton(onPressed:refreshingNotices?null:refreshNotices,
            color:Colors.white,tooltip:tr('Refresh notifications','දැනුම්දීම් යාවත්කාලීන කරන්න'),icon:const Icon(Icons.refresh)),
        ])),
      if(refreshingNotices||loadingWeather||loadingGuidance||farmSyncBusy)
        const Padding(padding:EdgeInsets.only(bottom:12),child:LinearProgressIndicator()),
      if(weatherError.isNotEmpty||guidanceError.isNotEmpty||farmConflict||farmPending||!farmSyncReady)
        panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(tr('Some information may be unavailable or outdated.','සමහර තොරතුරු ලබාගත නොහැකි හෝ පැරණි විය හැක.'),style:const TextStyle(fontWeight:FontWeight.bold)),
          if(weatherError.isNotEmpty)Text(weatherError),
          if(guidanceError.isNotEmpty)Text(guidanceError),
          if(farmConflict||farmPending||!farmSyncReady)Text(farmSyncStatus),
          TextButton(onPressed:refreshingNotices?null:refreshNotices,child:Text(tr('Refresh','යාවත්කාලීන කරන්න'))),
        ])),
      Row(children:[
        Expanded(child:Text(tr('Active notifications','සක්‍රීය දැනුම්දීම්'),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800))),
        TextButton(onPressed:unread==0?null:()=>markNoticesRead(entries),
          child:Text(tr('Mark all read','සියල්ල කියවූ ලෙස'))),
      ]),
      if(entries.isEmpty)panel(AgriEmpty(icon:Icons.notifications_none,
        title:tr('You are all caught up','නව දැනුම්දීම් නැත'),
        subtitle:tr('Active alerts and reminders will appear here. Refresh to check the latest data.','නව දැනුම්දීම් මෙහි පෙන්වනු ඇත. නවතම තොරතුරු සඳහා යාවත්කාලීන කරන්න.'))),
      for(final notice in ordered)panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          AgriIconTile(icon:noticeIcon(notice.kind),tint:noticeTint(notice.kind)),
          const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Wrap(spacing:8,runSpacing:5,crossAxisAlignment:WrapCrossAlignment.center,children:[
              Text(notice.title(si),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800)),
              if(!readNoticeIds.contains(notice.id))badge(tr('New','නව')),
            ]),
            const SizedBox(height:6),
            Text(notice.body(si),style:const TextStyle(color:agriMuted,height:1.45,fontSize:13)),
          ])),
        ]),
        const SizedBox(height:10),
        Wrap(alignment:WrapAlignment.end,spacing:8,runSpacing:4,children:[
          if(!readNoticeIds.contains(notice.id))
            TextButton(onPressed:()=>markNoticesRead([notice]),child:Text(tr('Mark read','කියවූ ලෙස'))),
          OutlinedButton.icon(onPressed:(){
            markNoticesRead([notice]);
            if(mounted)setState((){tab=notice.targetTab;inboxOpen=false;});
          },icon:const Icon(Icons.arrow_forward_rounded,size:17),label:Text(tr('Open','විවෘත කරන්න'))),
        ]),
      ])),
      const SizedBox(height:8),
      Text(tr('In-app alerts only. Read status is kept on this device for your account; no background push or scheduled Android notifications.',
        'යෙදුම තුළ පමණක් දැනුම්දීම් පෙන්වයි. කියවූ තත්ත්වය මෙම උපාංගයේ ඔබේ ගිණුම සඳහා සුරකියි.'),
        textAlign:TextAlign.center,style:const TextStyle(color:agriMuted,fontSize:12,height:1.4)),
      const SizedBox(height:12),
      OutlinedButton.icon(onPressed:()=>setState(()=>inboxOpen=false),icon:const Icon(Icons.arrow_back),label:Text(tr('Back to farm app','ගොවි යෙදුම වෙත'))),
    ]);
  }
  Future<void> loadGuidance() async {
    if(loadingGuidance)return;
    setState((){loadingGuidance=true;guidanceError='';});
    try {
      final g=await widget.session.get('/api/guidance');
      if(mounted)setState((){guidance=g['en'].toString();guidanceSi=g['si'].toString();noticeGuidanceLoaded=true;});
    }on AuthFailure catch(e){
      if(mounted){
        if(e.code==401)widget.signOut();
        else setState(()=>guidanceError='Unable to refresh officer guidance.');
      }
    }catch(e){
      if(mounted)setState(()=>guidanceError='Unable to refresh officer guidance.');
    }finally{if(mounted)setState(()=>loadingGuidance=false);}
  }
  List<Map<String,dynamic>> crops=[], records=[], tasks=[];
  Map<String,dynamic>? result, weather;
  Uint8List? photo;
  String photoName='leaf.jpg';
  String tr(String en,String sinhala)=>si?sinhala:en;
  @override
  void initState(){
    super.initState();
    final p=widget.prefs;
    farmer=p.getString(accountKey('farmer'))??widget.session.name;
    district=p.getString(accountKey('district'))??p.getString('district')??'Colombo';
    if(!locations.containsKey(district)) district='Colombo';
    si=p.getBool(accountKey('sinhala'))??p.getBool('sinhala')??false;
    endpoint=widget.session.endpoint;
    demoMode=p.getBool(accountKey('demo'))??false;
    restoreFarmCache();
    try{readNoticeIds=(widget.prefs.getStringList(noticeReadKey)??[]).toSet();}
    catch(_){readNoticeIds=<String>{};}
    noticeClockDay=today();
    // Recompute due/overdue reminders at midnight while the app is running.
    if(widget.fetchWeatherOnStart)noticeClock=Timer.periodic(const Duration(minutes:1),(_){
      if(!mounted)return;
      final day=today();
      if(day!=noticeClockDay)setState(()=>noticeClockDay=day);
    });
    syncFarm();
    if(widget.fetchWeatherOnStart)loadWeather();
    loadGuidance();
  }
  @override
  void dispose(){noticeClock?.cancel();super.dispose();}
  List<Map<String,dynamic>> readList(String key){
    try{return (jsonDecode(widget.prefs.getString(accountKey(key))??'[]') as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}
    catch(_){return [];}
  }
  Future<void> persistSettings() async {
    final p=widget.prefs;
    await p.setString(accountKey('farmer'),farmer);
    await p.setString(accountKey('district'),district);await p.setBool(accountKey('sinhala'),si);
    await p.setBool(accountKey('demo'),demoMode);
  }
  // The server is authoritative once a farmer's data is synced.
  // An account-scoped cache holds pending edits before any network write.
  int farmRevision=0;
  bool farmSyncBusy=false, farmSyncReady=false, farmPending=false, farmConflict=false, farmCacheInvalid=false;
  String farmSyncStatus='Connecting to PostgreSQL...';
  String get farmCacheKey=>accountKey('farm_sync_v1');
  bool get canEditFarm=>farmSyncReady&&!farmSyncBusy&&!farmConflict&&!farmPending;
  FarmData get currentFarm=>FarmData(crops:crops,tasks:tasks,records:records);
  FarmDatabase get farmDatabase=>FarmDatabase(widget.session);
  void applyFarm(FarmData data){crops=data.crops;tasks=data.tasks;records=data.records;}

  void restoreFarmCache(){
    // Existing account-specific local data is never deleted during migration.
    crops=readList('crops');records=readList('records');tasks=readList('tasks');
    final cached=widget.prefs.getString(farmCacheKey);
    if(cached==null){farmPending=!currentFarm.isEmpty;return;}
    try{
      final map=Map<String,dynamic>.from(jsonDecode(cached) as Map);
      final revision=(map['revision'] as num).toInt();
      if(revision<0 || map['pending'] is! bool)throw const FormatException('Invalid cache');
      final data=FarmData.decode(map['state'] as String);
      farmRevision=revision;farmPending=map['pending'] as bool;applyFarm(data);
    }catch(e){
      // Do not replace unreadable local data automatically.
      farmConflict=true;farmCacheInvalid=true;
      farmSyncStatus='Local sync cache cannot be read. Use the database copy after keeping a backup.';
    }
  }

  Future<void> saveFarmCache(FarmData data,int revision,bool pending)async{
    final ok=await widget.prefs.setString(farmCacheKey,jsonEncode({
      'revision':revision,'pending':pending,'state':data.encode()
    }));
    if(!ok)throw StateError('Local cache write failed');
  }

  String? get latestFarmBackup{
    final prefix=accountKey('farm_sync_backup_');
    final keys=widget.prefs.getKeys().where((k)=>k.startsWith(prefix)).toList()..sort();
    return keys.isEmpty?null:widget.prefs.getString(keys.last);
  }

  Future<void> archiveCurrentFarm()async{
    final key=accountKey('farm_sync_backup_${DateTime.now().microsecondsSinceEpoch}');
    final raw=farmCacheInvalid?(widget.prefs.getString(farmCacheKey)??currentFarm.encode()):currentFarm.encode();
    if(!(await widget.prefs.setString(key,raw)))throw StateError('Could not keep a local backup');
  }

  Future<void> showFarmBackup()async{
    final backup=latestFarmBackup;
    if(backup==null)return;
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Local backup (read only)'),
      content:SingleChildScrollView(child:SelectableText(backup)),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]));
  }

  Future<bool> syncFarm({bool useDatabase=false})async{
    if(!mounted||farmSyncBusy||(farmConflict&&!useDatabase))return false;
    setState((){farmSyncBusy=true;farmSyncReady=false;farmSyncStatus='Syncing farm records...';});
    bool localCacheWritten=!farmPending;
    try{
      final local=currentFarm;
      if(farmPending&&!useDatabase){
        // Store the exact pending snapshot and its base revision before sending.
        await saveFarmCache(local,farmRevision,true);
        localCacheWritten=true;
      }
      final remote=await farmDatabase.load();
      if(!mounted)return false;
      FarmData chosen=remote.data;
      int revision=remote.revision;
      if(useDatabase){
        // Explicit conflict resolution: preserve the local version first.
        await archiveCurrentFarm();
      }else if(farmPending&&!local.sameAs(remote.data)){
        if(remote.revision!=farmRevision){
          setState((){farmConflict=true;farmSyncStatus='Another device has a newer version. Your local changes are preserved.';});
          return false;
        }
        revision=await farmDatabase.save(farmRevision,local);
        chosen=local;
      }
      // If the server already has the pending snapshot (e.g. a lost response),
      // the sameAs comparison above makes the next retry idempotent.
      await saveFarmCache(chosen,revision,false);
      if(!mounted)return false;
      setState((){
        applyFarm(chosen);farmRevision=revision;farmPending=false;
        farmConflict=false;farmCacheInvalid=false;farmSyncReady=true;
        farmSyncStatus=revision==0?'Connected to PostgreSQL • no saved records yet':'Saved to PostgreSQL • version $revision';
      });
      return true;
    }on AuthFailure catch(e){
      if(mounted){
        if(e.code==401){widget.signOut();}
        else if(e.code==409){
          setState((){farmConflict=true;farmSyncStatus='A newer database version exists. Your local changes are preserved.';});
        }else if(e.code==400&&farmPending){
          setState((){farmConflict=true;farmSyncStatus='The database rejected the data size or format. Your local copy is preserved.';});
        }else{
          setState(()=>farmSyncStatus='Could not sync. Check Spring Boot and tap Retry.');
        }
      }
    }catch(e){
      if(mounted)setState(()=>farmSyncStatus=localCacheWritten
        ?'Could not sync. Local records are preserved. Tap Retry.'
        :'Local save failed. Keep the app open and tap Retry.');
    }finally{if(mounted)setState(()=>farmSyncBusy=false);}
    return false;
  }

  Future<void> useDatabaseCopy()async{
    if(farmSyncBusy)return;
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Load latest database records?'),
      content:const Text('Your current local version will be kept as a read-only backup on this device. The newer database copy will then be loaded. No database records will be removed.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Load database copy'))]));
    if(confirmed==true&&mounted)await syncFarm(useDatabase:true);
  }

  Future<bool> persist()async{
    // Called only after a crop/task/history edit. Lock further edits until synced.
    farmPending=true;
    return syncFarm();
  }

  Widget farmSyncPanel()=>panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Row(children:[
      AgriIconTile(icon:farmConflict?Icons.warning_amber_rounded:farmSyncReady?Icons.cloud_done_outlined:Icons.sync,tint:farmConflict?Colors.orange.shade800:forest,size:36),
      const SizedBox(width:9),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Farm database sync',style:TextStyle(fontWeight:FontWeight.bold)),
        Text(farmSyncStatus,style:const TextStyle(fontSize:12)),
      ])),
      if(!farmConflict)IconButton(onPressed:farmSyncBusy?null:()=>syncFarm(),tooltip:farmSyncReady?'Refresh from database':'Retry sync',icon:const Icon(Icons.sync)),
    ]),
    if(farmSyncBusy)const LinearProgressIndicator(),
    if(farmConflict)OutlinedButton(onPressed:farmSyncBusy?null:useDatabaseCopy,child:const Text('Load database copy (keep backup)')),
    if(latestFarmBackup!=null)TextButton(onPressed:showFarmBackup,child:const Text('View latest local backup')),
  ]));
  void toast(String text){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  String today()=>DateTime.now().toIso8601String().substring(0,10);
  Future<void> loadWeather() async {
    if(loadingWeather)return;
    final selected=district;
    setState((){loadingWeather=true;weatherError='';weather=null;noticeWeatherDistrict=null;});
    try {
      final coord=locations[selected]!;
      final uri=Uri.https('api.open-meteo.com','/v1/forecast',{
        'latitude':'${coord[0]}','longitude':'${coord[1]}',
        'current':'temperature_2m,relative_humidity_2m,precipitation,weather_code',
        'daily':'temperature_2m_max,temperature_2m_min,precipitation_sum','timezone':'Asia/Colombo','forecast_days':'3'});
      final response=await http.get(uri).timeout(const Duration(seconds:15));
      if(response.statusCode!=200)throw Exception('Weather service returned ${response.statusCode}');
      if(mounted&&selected==district)setState((){
        weather=Map<String,dynamic>.from(jsonDecode(response.body) as Map);
        noticeWeatherDistrict=selected;
      });
    }catch(e){if(mounted)setState(()=>weatherError='Weather unavailable. Check your internet connection and retry.');}
    finally{if(mounted){setState(()=>loadingWeather=false);if(selected!=district)loadWeather();}}
  }
  Future<void> pick(ImageSource source) async {
    try{
      final file=await ImagePicker().pickImage(source:source,maxWidth:1200,imageQuality:80);
      if(file==null)return;
      final bytes=await file.readAsBytes();
      if(bytes.length>10*1024*1024){toast('Please choose an image smaller than 10 MB.');return;}
      if(mounted)setState((){photo=bytes;photoName=file.name;result=null;});
    }catch(e){toast('Could not open photo source: $e');}
  }
  Future<void> analyze() async {
    if(photo==null||searching)return;
    setState((){searching=true;result=null;});
    try{
      Map<String,dynamic> out;
      if(demoMode){
        out={'crop':crop,'label':sample,'confidence':0.85,'demo':true};
      }else{
        final base=endpoint.replaceAll(RegExp(r'/+$'),'');
        final req=http.MultipartRequest('POST',Uri.parse('$base/api/detections/predict'));
        req.followRedirects=false;
        req.headers['Authorization']='Bearer ${widget.session.token}';
        req.fields['crop']=crop;
        req.files.add(http.MultipartFile.fromBytes('image',photo!,filename:photoName));
        final response=await http.Response.fromStream(await req.send().timeout(const Duration(seconds:30))).timeout(const Duration(seconds:30));
        if(response.statusCode==401){if(mounted)widget.signOut();return;}
        if(response.statusCode!=200){
          String message='Backend returned ${response.statusCode}. Check the model and backend.';
          try{
            final body=jsonDecode(response.body);
            if(body is Map && body['error'] is String)message=body['error'] as String;
          }catch(_){}
          throw Exception(message);
        }
        out=Map<String,dynamic>.from(jsonDecode(response.body) as Map);
        out['demo']=false;
      }
      out['date']=today();out['note']='';
      if(mounted)setState(()=>result=out);
    }catch(e){toast('Detection failed: $e');}
    finally{if(mounted)setState(()=>searching=false);}
  }
  Future<void> saveResult() async {
    if(result==null||!canEditFarm)return;
    setState((){records.insert(0,Map<String,dynamic>.from(result!));result=null;photo=null;});
    final synced=await persist();
    toast(synced?tr('Detection saved to database','පරීක්ෂණය දත්ත ගබඩාවට සුරකින ලදී'):'Sync pending. Check the database sync card.');
  }

  Widget panel(Widget child,{Color? color})=>Card(elevation:0,color:color??Colors.white,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22),side:const BorderSide(color:agriLine)),
    margin:const EdgeInsets.only(bottom:14),child:Padding(padding:const EdgeInsets.all(18),child:child));
  Widget heading(String title,[String? sub])=>Padding(padding:const EdgeInsets.only(bottom:18),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(title,style:const TextStyle(fontSize:29,height:1.15,fontWeight:FontWeight.w800,letterSpacing:-.6)),
      if(sub!=null)...[const SizedBox(height:6),Text(sub,style:const TextStyle(color:agriMuted,fontSize:14,height:1.4))],
    ]));
  Widget sectionHeading(String title,String kicker)=>Padding(padding:const EdgeInsets.only(bottom:12),child:Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(kicker,style:const TextStyle(color:agriMuted,fontSize:10,fontWeight:FontWeight.w800,letterSpacing:1.1)),
      const SizedBox(height:3),Text(title,style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800,letterSpacing:-.2)),
    ]));
  Widget badge(String text,{bool warn=false})=>Container(
    padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),
    decoration:BoxDecoration(color:warn?const Color(0xffFFF0CE):agriSoft,borderRadius:BorderRadius.circular(20)),
    child:Text(text,style:TextStyle(color:warn?const Color(0xff80560B):agriForest,fontSize:11,fontWeight:FontWeight.w800)));
  Widget stat(IconData icon,String value,String title,VoidCallback open)=>Expanded(child:Card(
    elevation:0,color:Colors.white,margin:const EdgeInsets.only(bottom:15),clipBehavior:Clip.antiAlias,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(19),side:const BorderSide(color:agriLine)),
    child:InkWell(onTap:open,child:Padding(padding:const EdgeInsets.all(12),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        AgriIconTile(icon:icon,size:34),const SizedBox(height:12),
        Text(value,style:const TextStyle(fontSize:25,fontWeight:FontWeight.w800,letterSpacing:-.7)),
        const SizedBox(height:2),Text(title,style:const TextStyle(color:agriMuted,fontSize:11,fontWeight:FontWeight.w600)),
      ])))));
  Widget home()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
      Expanded(child:heading(tr('Hello, $farmer','ආයුබෝවන්, $farmer'),tr('Your smart farming companion','ඔබේ සුහුරු ගොවිතැන් සහායකයා'))),
      Container(width:48,height:48,margin:const EdgeInsets.only(bottom:16),alignment:Alignment.center,
        decoration:BoxDecoration(color:agriSoft,borderRadius:BorderRadius.circular(16)),
        child:const Icon(Icons.person_outline,color:agriForest)),
    ]),
    Container(clipBehavior:Clip.antiAlias,margin:const EdgeInsets.only(bottom:20),
      decoration:BoxDecoration(
        gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[agriForest,Color(0xff287953)]),
        borderRadius:BorderRadius.circular(26)),
      child:Stack(children:[
        const Positioned.fill(child:AgriFieldPattern()),
        Padding(padding:const EdgeInsets.all(23),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            const AgriMark(size:54,light:true),const SizedBox(width:12),
            Flexible(child:Text(tr('AI CROP HEALTH','AI බෝග සෞඛ්‍යය'),style:const TextStyle(color:agriLime,fontSize:11,fontWeight:FontWeight.w800,letterSpacing:1.2))),
          ]),
          const SizedBox(height:20),
          Text(tr('Healthy crops\nstart here.','නිරෝගී බෝග\nමෙතැනින්.'),style:const TextStyle(color:Colors.white,fontSize:32,height:1.1,fontWeight:FontWeight.w800,letterSpacing:-0.7)),
          const SizedBox(height:10),
          Text(tr('Identify leaf symptoms and manage your farm in one place.','පත්‍ර ලක්ෂණ හඳුනාගෙන ඔබේ ගොවිපළ කළමනාකරණය කරන්න.'),style:const TextStyle(color:Color(0xffD6E9DB),fontSize:14,height:1.45)),
          const SizedBox(height:20),
          FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:agriLime,foregroundColor:agriForest),
            onPressed:()=>setState(()=>tab=1),icon:const Icon(Icons.document_scanner_outlined),label:Text(tr('Scan a leaf','පත්‍රය පරීක්ෂා කරන්න'))),
        ])),
      ])),
    farmSyncPanel(),
    panel(Row(children:[
      const AgriIconTile(icon:Icons.notifications_outlined),const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(tr('Notifications','දැනුම්දීම්'),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800)),
        Text(tr('$unreadNoticeCount unread • Weather and farm reminders','$unreadNoticeCount නොකියවූ • කාලගුණ සහ ගොවි කාර්ය'),style:const TextStyle(color:agriMuted,fontSize:12)),
      ])),
      IconButton(onPressed:toggleInbox,tooltip:tr('Open notifications','දැනුම්දීම් විවෘත කරන්න'),icon:const Icon(Icons.chevron_right)),
    ])),
    sectionHeading(tr('Farm overview','ගොවිපළ සාරාංශය'),tr('YOUR ACTIVITY','ඔබේ කටයුතු')),
    Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      stat(Icons.grass,'${crops.length}',tr('My crops','බෝග'),()=>setState(()=>tab=3)),
      const SizedBox(width:9),
      stat(Icons.history,'${records.length}',tr('Detections','පරීක්ෂණ'),()=>setState(()=>tab=4)),
      const SizedBox(width:9),
      stat(Icons.event,'${tasks.where((t)=>t['done']!=true).length}',tr('Tasks','කාර්ය'),()=>setState(()=>tab=3)),
    ]),
    panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const AgriIconTile(icon:Icons.cloud_outlined),const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(tr('Weather today','අද කාලගුණය'),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800)),
          Text(district,style:const TextStyle(color:agriMuted,fontSize:13)),
        ])),IconButton(onPressed:()=>setState(()=>tab=2),tooltip:'Open weather',icon:const Icon(Icons.arrow_forward_rounded))]),
      const SizedBox(height:14),
      if(weather!=null)Row(children:[
        Expanded(child:Text('${weather!['current']['temperature_2m']}°C',style:const TextStyle(fontSize:31,fontWeight:FontWeight.w800,letterSpacing:-1))),
        Expanded(child:Text('${weather!['current']['relative_humidity_2m']}% humidity',style:const TextStyle(color:agriMuted,fontWeight:FontWeight.w600))),
      ])else Text(loadingWeather?'Loading forecast…':'Forecast unavailable',style:const TextStyle(color:agriMuted)),
      const SizedBox(height:5),
      TextButton.icon(onPressed:()=>setState(()=>tab=2),icon:const Icon(Icons.water_drop_outlined,size:18),label:Text(tr('View crop-health risks','අවදානම් බලන්න'))),
    ])),
    panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const AgriIconTile(icon:Icons.support_agent),const SizedBox(width:12),
        Expanded(child:Text(tr('Officer guidance','නිලධාරී උපදෙස්'),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16))),
        IconButton(onPressed:loadingGuidance?null:loadGuidance,tooltip:'Refresh guidance',icon:const Icon(Icons.refresh))]),
      const SizedBox(height:12),
      if(loadingGuidance)const LinearProgressIndicator(),
      Text(si?guidanceSi:guidance,style:const TextStyle(height:1.5)),
      if(guidanceError.isNotEmpty)Text(guidanceError,style:const TextStyle(color:agriMuted)),
    ])),
    sectionHeading(tr('Recent detections','මෑත පරීක්ෂණ'),tr('LATEST ACTIVITY','මෑත කටයුතු')),
    panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      if(records.isEmpty)AgriEmpty(icon:Icons.document_scanner_outlined,title:tr('No detections yet','තවම පරීක්ෂණ නැත'),subtitle:tr('Scan a leaf to start your crop health history.','බෝග ඉතිහාසය ආරම්භ කිරීමට පත්‍රයක් පරීක්ෂා කරන්න.'))
      else ...records.take(3).map((r)=>ListTile(contentPadding:EdgeInsets.zero,
        leading:const AgriIconTile(icon:Icons.eco_outlined),title:Text('${r['label']}',style:const TextStyle(fontWeight:FontWeight.w700)),
        subtitle:Text('${r['crop']} • ${r['date']}'),trailing:r['demo']==true?badge('Demo',warn:true):null)),
      TextButton.icon(onPressed:()=>setState(()=>tab=4),icon:const Icon(Icons.arrow_forward_rounded,size:18),label:Text(tr('View history','ඉතිහාසය බලන්න'))),
    ])),
  ]);
  Widget scan()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    heading(tr('Leaf scanner','පත්‍ර පරීක්ෂාව'),tr('Capture or upload a clear leaf image','පැහැදිලි පත්‍ර ඡායාරූපයක් එක් කරන්න')),
    panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      sectionHeading(tr('Select crop','බෝගය තෝරන්න'),'01 / ${tr('CROP','බෝගය')}'),
      DropdownButtonFormField<String>(value:crop,
        decoration:InputDecoration(labelText:tr('Crop','බෝගය'),prefixIcon:const Icon(Icons.grass)),
        items:cropTypes.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),
        onChanged:searching?null:(v)=>setState((){crop=v!;result=null;})),
      const SizedBox(height:10),
      Text(tr('Choose the exact crop shown in the photo. A crop must have a trained model before AI scanning works.','ඡායාරූපයේ ඇති නිවැරදි බෝගය තෝරන්න. AI පරීක්ෂාව සඳහා එම බෝගයේ පුහුණු කළ ආකෘතියක් අවශ්‍යය.'),style:const TextStyle(fontSize:12,color:agriMuted,height:1.45)),
      const SizedBox(height:22),
      sectionHeading(tr('Leaf photograph','පත්‍ර ඡායාරූපය'),'02 / ${tr('IMAGE','රූපය')}'),
      Container(height:232,decoration:BoxDecoration(color:agriCanvas,borderRadius:BorderRadius.circular(20),border:Border.all(color:agriLine)),
        clipBehavior:Clip.antiAlias,
        child:photo==null?Center(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
          const AgriIconTile(icon:Icons.document_scanner_outlined,size:72),
          const SizedBox(height:16),
          Text(tr('Add a leaf photo','පත්‍ර ඡායාරූපයක් එක් කරන්න'),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w700)),
          const SizedBox(height:6),
          Text(tr('Good light • one leaf • clear focus','හොඳ ආලෝකය • එක් පත්‍රයක්'),style:const TextStyle(fontSize:12,color:agriMuted)),
        ])):Stack(fit:StackFit.expand,children:[
          Image.memory(photo!,fit:BoxFit.contain),
          Positioned(left:10,bottom:10,child:badge(tr('Image ready','රූපය සූදානම්'))),
        ])),
      const SizedBox(height:12),
      Row(children:[
        Expanded(child:OutlinedButton.icon(onPressed:searching?null:()=>pick(ImageSource.camera),
          icon:const Icon(Icons.camera_alt_outlined),label:Text(tr('Camera','කැමරාව')))),
        const SizedBox(width:8),
        Expanded(child:OutlinedButton.icon(onPressed:searching?null:()=>pick(ImageSource.gallery),
          icon:const Icon(Icons.photo_library_outlined),label:Text(tr('Gallery','ගැලරිය')))),
      ]),
      const SizedBox(height:18),
      if(demoMode)...[
        badge('DEMO – NOT AI CLASSIFICATION',warn:true),
        const SizedBox(height:10),
        const Text('Demo mode uses your selected example; it does not diagnose the uploaded image.'),
        const SizedBox(height:10),
        DropdownButtonFormField<String>(value:sample,decoration:const InputDecoration(labelText:'Sample result'),
          items:['Healthy leaf','Leaf spot','Pest damage'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),
          onChanged:searching?null:(v)=>setState(()=>sample=v!)),
        const SizedBox(height:14),
      ],
      FilledButton.icon(onPressed:photo==null||searching?null:analyze,
        icon:searching?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.auto_awesome_outlined),
        label:Text(searching?'Processing…':demoMode?'Run demo scan':tr('Analyze with AI','AI මගින් පරීක්ෂා කරන්න'))),
      if(searching)...[const SizedBox(height:12),const LinearProgressIndicator()],
    ])),
    if(result!=null)panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        AgriIconTile(icon:result!['label'].toString().toLowerCase().contains('uncertain')?Icons.help_outline:Icons.analytics_outlined,size:48),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          badge(result!['demo']==true?'Simulated result':'Model prediction',warn:result!['demo']==true||result!['label'].toString().toLowerCase().contains('uncertain')),
          const SizedBox(height:9),
          Text('${result!['label']}',style:const TextStyle(fontSize:23,height:1.2,fontWeight:FontWeight.w800)),
          Text('${result!['crop']}',style:const TextStyle(color:agriMuted,fontSize:13)),
        ])),
      ]),
      const SizedBox(height:18),
      Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:agriCanvas,borderRadius:BorderRadius.circular(17)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            Expanded(child:Text(result!['demo']==true?'Sample confidence':'Model confidence',style:const TextStyle(color:agriMuted,fontSize:13))),
            Text('${((result!['confidence'] as num)*100).toStringAsFixed(1)}%',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:22,color:agriForest)),
          ]),
          const SizedBox(height:10),
          ClipRRect(borderRadius:BorderRadius.circular(10),child:LinearProgressIndicator(minHeight:7,
             value:(result!['confidence'] as num).toDouble().clamp(0.0,1.0).toDouble())),
          const SizedBox(height:8),
          const Text('A model score is not a confirmed diagnosis.',style:TextStyle(fontSize:12,color:agriMuted)),
        ])),
      const SizedBox(height:20),
      sectionHeading(tr('Recommended next steps','නිර්දේශිත ඊළඟ පියවර'),'GUIDANCE'),
      DiseaseGuidancePanel(crop: result!['crop'].toString(), label: result!['label'].toString(), sinhala: si, fallback: '', demo: result!['demo']==true),
      if(result!['demo']!=true)...[
        const Divider(),
        Text(tr('General officer guidance','සාමාන්‍ය නිලධාරී උපදෙස්'),style:const TextStyle(fontWeight:FontWeight.w800)),
        const SizedBox(height:6),
        Text(si?guidanceSi:guidance,style:const TextStyle(height:1.4)),
      ],
      const SizedBox(height:16),
      FilledButton.icon(onPressed:canEditFarm?saveResult:null,icon:const Icon(Icons.bookmark_add_outlined),label:Text(tr('Save detection','සුරකින්න'))),
    ])),
  ]);
  Widget weatherPage(){
    final current=weather?['current'] as Map?;
    final daily=weather?['daily'] as Map?;
    final humidity=current?['relative_humidity_2m'] as num?;
    final precipitation=current?['precipitation'] as num?;
    final elevated=(humidity??0)>=80||(precipitation??0)>0;
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      heading(tr('Weather & crop risks','කාලගුණය සහ බෝග අවදානම්'),'District-level forecast • Open-Meteo'),
      panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      DropdownButtonFormField<String>(value:district,decoration:const InputDecoration(labelText:'District'),items:locations.keys.map((d)=>DropdownMenuItem(value:d,child:Text(d))).toList(),onChanged:(d){setState(()=>district=d!);persistSettings();loadWeather();}),
      const SizedBox(height:16),if(loadingWeather)const Center(child:CircularProgressIndicator()) else if(current!=null)...[
        Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:agriForest,borderRadius:BorderRadius.circular(20)),
          child:Column(children:[
            Row(children:[const Icon(Icons.wb_cloudy_outlined,size:48,color:agriLime),const SizedBox(width:15),
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(district,style:const TextStyle(color:Color(0xffD6E9DB),fontSize:13)),
                Text('${current['temperature_2m']}°C',style:const TextStyle(color:Colors.white,fontSize:42,fontWeight:FontWeight.w800,letterSpacing:-1)),
              ]))]),
            const Divider(color:Color(0xff46745D)),
            Row(children:[Expanded(child:Column(children:[const Icon(Icons.water_drop_outlined,color:agriLime,size:23),
              const SizedBox(height:4),Text('$humidity%',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:17)),
              const Text('Humidity',style:TextStyle(color:Color(0xffD6E9DB),fontSize:12))])),
              Expanded(child:Column(children:[const Icon(Icons.grain,color:agriLime,size:23),
              const SizedBox(height:4),Text('$precipitation mm',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:17)),
              const Text('Rain',style:TextStyle(color:Color(0xffD6E9DB),fontSize:12))]))]),
          ]))
      ]else Text(weatherError),TextButton.icon(onPressed:loadingWeather?null:loadWeather,icon:const Icon(Icons.refresh),label:const Text('Refresh forecast'))])),
      if(current!=null)panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[badge(elevated?'Elevated moisture risk':'Lower moisture risk',warn:elevated),
        const SizedBox(height:12),Text(elevated?'Moist conditions may favor some leaf diseases. Inspect plants for unusual symptoms.':'The current moisture readings are below the example alert threshold. Continue routine checks.'),
        const SizedBox(height:8),const Text('Illustrative rule: humidity ≥80% or current precipitation >0 mm. This is not a validated disease forecast.',style:TextStyle(fontSize:13,color:Colors.black54))])),
      if(daily!=null)panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[sectionHeading(tr('3-day outlook','දින තුනක කාලගුණය'),'FORECAST'),for(int i=0;i<(daily['time'] as List).length;i++)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today_outlined),title:Text('${daily['time'][i]}'),subtitle:Text('Rain: ${daily['precipitation_sum'][i]} mm'),trailing:Text('${daily['temperature_2m_min'][i]}° / ${daily['temperature_2m_max'][i]}°'))])),
      const Text('Weather provider: Open-Meteo • District centre coordinates',style:TextStyle(color:Colors.black54,fontSize:12))
    ]);
  }
  // AGRISENSE_DIALOG_LIFECYCLE_FIX
  // A popped dialog can still render during its exit animation. Wait until
  // the route's overlay is removed before disposing its text controllers.
  Future<T?> showFarmDialog<T>({required BuildContext context,required WidgetBuilder builder}) async {
    final navigator=Navigator.of(context,rootNavigator:true);
    final route=DialogRoute<T>(
      context:context,
      builder:builder,
      themes:InheritedTheme.capture(from:context,to:navigator.context),
    );
    final value=await navigator.push<T>(route);
    await route.completed;
    return value;
  }

  Future<void> addCrop() async{
    if(!canEditFarm)return;
    String chosen=cropTypes.first;final controller=TextEditingController();DateTime date=DateTime.now();
    final value=await showFarmDialog<Map<String,dynamic>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:const Text('Add crop'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      DropdownButtonFormField<String>(value:chosen,items:cropTypes.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),onChanged:(v)=>update(()=>chosen=v!)),
      const SizedBox(height:12),TextField(controller:controller,maxLength:120,decoration:const InputDecoration(labelText:'Plot / variety')),
      TextButton.icon(onPressed:()async{final d=await showDatePicker(context:ctx,initialDate:date,firstDate:DateTime(2000),lastDate:DateTime(2100));if(d!=null&&ctx.mounted)update(()=>date=d);},icon:const Icon(Icons.event),label:Text(date.toIso8601String().substring(0,10)))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,{'name':chosen,'plot':controller.text.trim(),'date':date.toIso8601String().substring(0,10)}),child:const Text('Add'))])));
    controller.dispose();if(value!=null&&mounted&&canEditFarm){setState(()=>crops.add(value));persist();}
  }
  Future<void> addTask() async{
    if(!canEditFarm)return;
    final controller=TextEditingController();DateTime date=DateTime.now();
    final value=await showFarmDialog<Map<String,dynamic>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:const Text('Schedule activity'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:controller,maxLength:160,decoration:const InputDecoration(labelText:'Activity')),TextButton.icon(onPressed:()async{final d=await showDatePicker(context:ctx,initialDate:date,firstDate:DateTime(2000),lastDate:DateTime(2100));if(d!=null&&ctx.mounted)update(()=>date=d);},icon:const Icon(Icons.event),label:Text(date.toIso8601String().substring(0,10)))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:(){if(controller.text.trim().isNotEmpty)Navigator.pop(ctx,{'title':controller.text.trim(),'date':date.toIso8601String().substring(0,10),'done':false});},child:const Text('Save'))])));
    controller.dispose();if(value!=null&&mounted&&canEditFarm){setState(()=>tasks.add(value));persist();}
  }
  Widget farm()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    heading(tr('My farm','මගේ ගොවිපළ'),tr('Manage crops and seasonal activities','බෝග සහ කාලානුරූපී කටයුතු')),
    Row(children:[Expanded(child:FilledButton.icon(onPressed:canEditFarm?addCrop:null,icon:const Icon(Icons.add),label:const Text('Add crop'))),const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:canEditFarm?addTask:null,icon:const Icon(Icons.event),label:const Text('Add task')))]),const SizedBox(height:16),
    panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[sectionHeading(tr('Crop profiles','බෝග පැතිකඩ'),'CROPS'),if(crops.isEmpty)const AgriEmpty(icon:Icons.grass,title:'No crops yet',subtitle:'Add a crop to organize your farm.'),...crops.asMap().entries.map((e)=>ListTile(contentPadding:EdgeInsets.zero,leading:const AgriIconTile(icon:Icons.grass),title:Text('${e.value['name']}'),subtitle:Text('${e.value['plot']} • ${e.value['date']}'),trailing:IconButton(tooltip:'Remove crop',icon:const Icon(Icons.delete_outline),onPressed:canEditFarm?()async{if(await confirmRemove()&&mounted&&canEditFarm){setState(()=>crops.removeAt(e.key));persist();}}:null)))])),
    panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[sectionHeading(tr('Crop calendar','බෝග දින දර්ශනය'),'ACTIVITIES'),if(tasks.isEmpty)const AgriEmpty(icon:Icons.event_note_outlined,title:'No scheduled activities',subtitle:'Add a task to plan your next farm activity.'),...tasks.asMap().entries.map((e)=>CheckboxListTile(contentPadding:EdgeInsets.zero,value:e.value['done']==true,title:Text('${e.value['title']}'),subtitle:Text('${e.value['date']}'),onChanged:canEditFarm?(v){setState(()=>e.value['done']=v);persist();}:null,secondary:IconButton(icon:const Icon(Icons.close),onPressed:canEditFarm?()async{if(await confirmRemove()&&mounted&&canEditFarm){setState(()=>tasks.removeAt(e.key));persist();}}:null)))]))
  ]);
  Future<bool> confirmRemove()async=>await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Remove this record?'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Remove'))]))??false;
  Future<void> editNote(Map<String,dynamic> r)async{
    if(!canEditFarm)return;
    final field=TextEditingController(text:r['note']?.toString()??'');
    final value=await showFarmDialog<String>(context:context,builder:(c)=>AlertDialog(title:const Text('Follow-up notes'),content:TextField(controller:field,maxLines:4,maxLength:1000,decoration:const InputDecoration(hintText:'Observations or officer advice')),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,field.text),child:const Text('Save'))]));
    field.dispose();if(value!=null&&mounted&&canEditFarm){setState(()=>r['note']=value);persist();}
  }
  Widget history()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    heading(tr('Detection history','පරීක්ෂණ ඉතිහාසය'),'Account-synced saved history and follow-up notes'),
    if(records.isEmpty)panel(const AgriEmpty(icon:Icons.history,title:'No detections yet',subtitle:'Use the scanner to add your first detection.')),
    ...records.map((r)=>panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      badge(r['demo']==true?'Demo result':'AI prediction',warn:r['demo']==true),
      const SizedBox(height:9),Text('${r['label']}',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:20)),Text('${r['crop']} • ${r['date']}'),
      if((r['note']??'').toString().isNotEmpty)Text('Note: ${r['note']}'),
      TextButton.icon(onPressed:canEditFarm?()=>editNote(r):null,icon:const Icon(Icons.edit_note),label:const Text('Edit follow-up note'))])))
  ]);
  Future<void> settings()async{
    final name=TextEditingController(text:farmer);
    bool demo=demoMode,localSi=si;
    final saved=await showFarmDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:const Text('Farmer settings'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:name,decoration:const InputDecoration(labelText:'Farmer name')),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('සිංහල / Sinhala'),value:localSi,onChanged:(v)=>update(()=>localSi=v)),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Demo mode'),subtitle:const Text('Disable only after the AI server is running.'),value:demo,onChanged:(v)=>update(()=>demo=v)),
      const SizedBox(height:8),
      Text('Account: ${widget.session.username}'),
      Text('Backend: $endpoint',style:const TextStyle(fontSize:12)),
      const Text('Sign out to change the backend URL.',style:TextStyle(fontSize:12))
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save'))])));
    final chosenName=name.text.trim();
    name.dispose();
    if(saved==true&&mounted){
      setState((){farmer=chosenName.isEmpty?'Farmer':chosenName;demoMode=demo;si=localSi;result=null;});
      await persistSettings();
    }
  }
  @override
  Widget build(BuildContext context)=>PopScope(
    canPop:!inboxOpen,
    onPopInvokedWithResult:(didPop,result){if(!didPop&&inboxOpen&&mounted)setState(()=>inboxOpen=false);},
    child:Scaffold(
    appBar:AppBar(leading:inboxOpen?IconButton(onPressed:()=>setState(()=>inboxOpen=false),tooltip:tr('Back','ආපසු'),icon:const Icon(Icons.arrow_back)):null,title:const Row(children:[AgriMark(size:36),SizedBox(width:10),Flexible(child:Text('AgriSense LK',overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:forest)))]),actions:[notificationBell(),IconButton(onPressed:farmSyncBusy?null:widget.signOut,tooltip:'Sign out',icon:const Icon(Icons.logout)),IconButton(onPressed:settings,tooltip:'Settings',icon:const Icon(Icons.settings_outlined))]),
    body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),
      child:ListView(key:ValueKey(inboxOpen?'notifications':tab.toString()),padding:const EdgeInsets.fromLTRB(18,12,18,28),children:[
        if(inboxOpen)notificationPage() else ...[
          if(tab!=0&&tab!=2)farmSyncPanel(),
          [home,scan,weatherPage,farm,history][tab](),
        ],
      ])))),
    bottomNavigationBar:inboxOpen?null:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:[
      NavigationDestination(icon:const Icon(Icons.home_outlined),selectedIcon:const Icon(Icons.home_rounded,color:agriForest),label:tr('Home','මුල් පිටුව')),
      NavigationDestination(icon:const Icon(Icons.document_scanner_outlined),selectedIcon:const Icon(Icons.document_scanner,color:agriForest),label:tr('Scan','පරීක්ෂා')),
      NavigationDestination(icon:const Icon(Icons.cloud_outlined),selectedIcon:const Icon(Icons.cloud,color:agriForest),label:tr('Weather','කාලගුණය')),
      NavigationDestination(icon:const Icon(Icons.grass),label:tr('My farm','ගොවිපළ')),
      NavigationDestination(icon:const Icon(Icons.history),selectedIcon:const Icon(Icons.history,color:agriForest),label:tr('History','ඉතිහාසය'))])));
}
