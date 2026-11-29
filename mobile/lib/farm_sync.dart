import 'dart:convert';
import 'auth.dart';

class FarmData {
  final List<Map<String,dynamic>> crops,tasks,records;
  const FarmData({required this.crops,required this.tasks,required this.records});

  factory FarmData.decode(String encoded) {
    final decoded=Map<String,dynamic>.from(jsonDecode(encoded) as Map);
    List<Map<String,dynamic>> list(String key) =>
      (decoded[key] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
    return FarmData(crops:list('crops'),tasks:list('tasks'),records:list('records'));
  }
  Map<String,dynamic> toMap()=>{'crops':crops,'tasks':tasks,'records':records};
  String encode()=>jsonEncode(toMap());
  bool get isEmpty=>crops.isEmpty&&tasks.isEmpty&&records.isEmpty;
  // PostgreSQL jsonb may return keys in a different order.
  // Compare normalized object keys, but preserve list order.
  static dynamic _ordered(dynamic value){
    if(value is Map){
      final keys=value.keys.cast<String>().toList()..sort();
      return {for(final key in keys)key:_ordered(value[key])};
    }
    if(value is List)return value.map(_ordered).toList();
    // jsonb may normalize 1.0 to 1; preserve equality for JSON numbers.
    if(value is double&&value.isFinite&&value==value.roundToDouble())return value.toInt();
    return value;
  }
  bool sameAs(FarmData other)=>jsonEncode(_ordered(toMap()))==jsonEncode(_ordered(other.toMap()));
}

class FarmVersion {
  final int revision;
  final FarmData data;
  const FarmVersion(this.revision,this.data);
  factory FarmVersion.fromApi(Map<String,dynamic> response) =>
    FarmVersion((response['revision'] as num).toInt(),FarmData.decode(response['state'] as String));
}

class FarmDatabase {
  final AuthSession session;
  const FarmDatabase(this.session);
  Future<FarmVersion> load()async=>FarmVersion.fromApi(await session.get('/api/farm/state'));
  Future<int> save(int revision,FarmData data) async {
    final response=await session.put('/api/farm/state',{'revision':revision,'state':data.encode()});
    return (response['revision'] as num).toInt();
  }
}
