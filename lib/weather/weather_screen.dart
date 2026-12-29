// ignore_for_file: unnecessary_underscores
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../main.dart';

class WeatherScreen extends StatefulWidget { const WeatherScreen({super.key}); @override State<WeatherScreen> createState() => _WeatherScreenState(); }

class _WeatherScreenState extends State<WeatherScreen> {
  Map<String,dynamic>? data; bool loading=true; int tab=0; Position? position; String? locationName;
  static const fallback={'current':{'temperature_2m':22,'relative_humidity_2m':68,'weather_code':2,'wind_speed_10m':12},'daily':{'time':['2025-01-01','2025-01-02','2025-01-03','2025-01-04','2025-01-05','2025-01-06','2025-01-07'],'temperature_2m_max':[25,26,24,23,25,27,26],'temperature_2m_min':[16,17,15,14,16,18,17],'weather_code':[2,0,61,3,1,0,2]},'hourly':{'time':['2025-01-01T20:00','2025-01-01T21:00','2025-01-01T22:00','2025-01-01T23:00','2025-01-02T00:00','2025-01-02T01:00'],'temperature_2m':[22,21,20,19,18,18],'weather_code':[2,2,3,3,1,1]}};
  @override void initState(){super.initState();load();}
  Future<Position?> _currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return null;
    return Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium)).timeout(const Duration(seconds: 8));
  }
  Future<void> load() async { setState(()=>loading=true); try { position=await _currentPosition(); if(position==null) throw StateError('Location unavailable'); final p=position!; try { final geo=Uri.https('geocoding-api.open-meteo.com','/v1/reverse',{'latitude':'${p.latitude}','longitude':'${p.longitude}','count':'1','language':'en','format':'json'}); final gr=await http.get(geo).timeout(const Duration(seconds:5)); if(gr.statusCode==200){final results=(jsonDecode(gr.body) as Map<String,dynamic>)['results'] as List?; if(results!=null&&results.isNotEmpty){final item=results.first as Map<String,dynamic>; final city=item['city']??item['town']??item['village']??item['name']; final country=item['country']; if(city!=null)locationName='$city${country==null?'':', $country'}';}}} catch(_) {} final u=Uri.https('api.open-meteo.com','/v1/forecast',{'latitude':'${p.latitude}','longitude':'${p.longitude}','current':'temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m','hourly':'temperature_2m,weather_code','daily':'temperature_2m_max,temperature_2m_min,weather_code','timezone':'auto','forecast_days':'7'}); final r=await http.get(u).timeout(const Duration(seconds:10)); if(r.statusCode==200)data=jsonDecode(r.body); } catch(_){data=null;} if(mounted)setState(()=>loading=false); }
  Map<String,dynamic> get w=>data??fallback; Map<String,dynamic> get c=>Map<String,dynamic>.from(w['current']); Map<String,dynamic> get d=>Map<String,dynamic>.from(w['daily']); Map<String,dynamic> get h=>Map<String,dynamic>.from(w['hourly']);
  String t(String en,String bn,Language l)=>l==Language.english?en:bn; String digits(String s,Language l)=>l==Language.english?s:s.replaceAllMapped(RegExp(r'\d'),(m)=>'০১২৩৪৫৬৭৮৯'[int.parse(m.group(0)!)]); String n(dynamic v,Language l,[String s=''])=>v==null?'--':'${digits((v as num).round().toString(),l)}$s'; int code(dynamic x)=>(x as num?)?.toInt()??2;
  IconData icon(int x)=>x==0?Icons.wb_sunny_rounded:x>=95?Icons.thunderstorm_rounded:x>=51?Icons.grain_rounded:Icons.cloud_rounded;
  String condition(int x,Language l)=>switch(x){0=>t('Sunny','রৌদ্রোজ্জ্বল',l),1||2=>t('Partly Cloudy','আংশিক মেঘলা',l),3=>t('Cloudy','মেঘলা',l),45||48=>t('Foggy','কুয়াশাচ্ছন্ন',l),51||53||55||61||63||65=>t('Light Rain','হালকা বৃষ্টি',l),80||81||82=>t('Rain Showers','বৃষ্টির ঝাপটা',l),95||96||99=>t('Thunderstorm','বজ্রঝড়',l),_=>t('Clear','পরিষ্কার',l)};
  String hour(dynamic x,int i,Language l){final q=x.toString();final z=int.tryParse(q.substring(11,13))??0;return i==0?t('Now','এখন',l):'${digits('${z%12==0?12:z%12}',l)} ${z>=12?'PM':'AM'}';}
  String weekday(dynamic x,int i,Language l){final z=DateTime.tryParse(x.toString())??DateTime.now().add(Duration(days:i));const en=['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];const bn=['সোমবার','মঙ্গলবার','বুধবার','বৃহস্পতিবার','শুক্রবার','শনিবার','রবিবার'];return(l==Language.english?en:bn)[z.weekday-1];}
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Language>(
      valueListenable: languageNotifier,
      builder: (_, l, __) {
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0E4D3B), Color(0xFF06281E), Color(0xFF041B14)],
              ),
            ),
            child: SafeArea(
              child: loading
                  ? Column(children: [_pageHeading(l), const Expanded(child: Center(child: CircularProgressIndicator(color: gold)))])
                  : CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 105),
                          sliver: SliverList(
                            delegate: SliverChildListDelegate([
                              _pageHeading(l),
                              const SizedBox(height: 18),
                              header(l),
                              const SizedBox(height: 18),
                              hero(l),
                              const SizedBox(height: 18),
                              highlights(l),
                              const SizedBox(height: 26),
                              title(t("Today's Forecast", 'আজকের পূর্বাভাস', l), t('See More ›', 'আরও দেখুন ›', l)),
                              hourly(l),
                              const SizedBox(height: 26),
                              title(t('Next 7 Days', 'আগামী ৭ দিন', l), null),
                              daily(l),
                            ]),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
  Widget glass(Widget child,{EdgeInsets pad=const EdgeInsets.all(16),double r=20,Color? color})=>ClipRRect(borderRadius:BorderRadius.circular(r),child:BackdropFilter(filter:ImageFilter.blur(sigmaX:14,sigmaY:14),child:Container(padding:pad,decoration:BoxDecoration(color:color??Colors.white.withAlpha(18),borderRadius:BorderRadius.circular(r),border:Border.all(color:gold.withAlpha(90))),child:child)));
  Widget _pageHeading(Language l) => Row(children: [
    IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_ios_new_rounded, color: gold), tooltip: t('Back', 'ফিরে যান', l), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
    const SizedBox(width: 12),
    Text(t('Weather', 'আবহাওয়া', l), style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800)),
  ]);
  Widget header(Language l)=>Row(children:[Expanded(child:glass(Row(children:[const Icon(Icons.search,color:gold),const SizedBox(width:8),Expanded(child:Text(t('Search city or region...','শহর বা অঞ্চল খুঁজুন...',l),style:const TextStyle(color:Colors.white60))),const Icon(Icons.location_on_outlined,color:Colors.white70),const SizedBox(width:8),const Icon(Icons.mic_none,color:Colors.white70)]),pad:const EdgeInsets.symmetric(horizontal:14,vertical:13),r:16)),const SizedBox(width:10),GestureDetector(onTap:()=>languageNotifier.value=l==Language.english?Language.bengali:Language.english,child:glass(Text(l==Language.english?'EN | বাং':'EN | বাংলা',style:const TextStyle(color:gold,fontWeight:FontWeight.bold)),pad:const EdgeInsets.symmetric(horizontal:12,vertical:13),r:16))]);
  Widget hero(Language l){final x=code(c['weather_code']);final location=position==null?t('Location unavailable','লোকেশন পাওয়া যায়নি',l):(locationName??t('Current Location','বর্তমান লোকেশন',l));return glass(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[const Icon(Icons.near_me,color:gold,size:18),const SizedBox(width:7),Text(location,style:const TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.w700)),const Spacer(),Text(digits('${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}',l),style:const TextStyle(color:Colors.white60))]),const SizedBox(height:22),Row(children:[Icon(icon(x),color:const Color(0xFFF3D06B),size:76),const SizedBox(width:18),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(n(c['temperature_2m'],l,'°C'),style:const TextStyle(color:Colors.white,fontSize:52,fontWeight:FontWeight.w800,height:.9)),const SizedBox(height:7),Text(condition(x,l),style:const TextStyle(color:Colors.white,fontSize:17)),const SizedBox(height:5),Text('${t('H','সর্বোচ্চ',l)}: ${n((d['temperature_2m_max'] as List)[0],l,'°')}  ${t('L','সর্বনিম্ন',l)}: ${n((d['temperature_2m_min'] as List)[0],l,'°')}',style:const TextStyle(color:Colors.white60))])])]));}
  Widget highlights(Language l)=>Row(children:[highlight(Icons.water_drop_outlined,t('Humidity','আর্দ্রতা',l),n(c['relative_humidity_2m'],l,'%'),t('Normal','স্বাভাবিক',l)),const SizedBox(width:9),highlight(Icons.air,t('Wind','বাতাস',l),n(c['wind_speed_10m'],l,' km/h'),t('Calm','শান্ত',l)),const SizedBox(width:9),highlight(Icons.thermostat_outlined,t('Feels Like','অনুভূত তাপমাত্রা',l),n(c['temperature_2m'],l,'°C'),t('Cool','শীতল',l))]);
  Widget highlight(IconData i,String a,String b,String z)=>Expanded(child:glass(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(i,color:gold,size:22),const SizedBox(height:8),Text(a,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white60,fontSize:11)),Text(b,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:14)),Text(z,style:const TextStyle(color:Color(0xFFF3D06B),fontSize:10))]),pad:const EdgeInsets.all(11),r:17));
  Widget title(String a,String? b)=>Row(children:[Text(a,style:const TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w800)),const Spacer(),if(b!=null)Text(b,style:const TextStyle(color:Color(0xFFF3D06B),fontWeight:FontWeight.w600))]);
  Widget hourly(Language l){final ts=h['time'] as List,vs=h['temperature_2m'] as List,cs=h['weather_code'] as List;return SizedBox(height:142,child:ListView.separated(scrollDirection:Axis.horizontal,padding:const EdgeInsets.only(top:14),itemCount:ts.length.clamp(0,12),separatorBuilder:(_,__)=>const SizedBox(width:10),itemBuilder:(_,i)=>glass(Column(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(hour(ts[i],i,l),style:TextStyle(color:i==0?gold:Colors.white70,fontWeight:FontWeight.bold)),Icon(icon(code(cs[i])),color:const Color(0xFFF3D06B),size:27),Text(n(vs[i],l,'°'),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold))]),pad:const EdgeInsets.symmetric(horizontal:17,vertical:13),r:18,color:i==0?gold.withAlpha(40):null)));}
  Widget daily(Language l){final ts=d['time'] as List,ma=d['temperature_2m_max'] as List,mi=d['temperature_2m_min'] as List,cs=d['weather_code'] as List;return Column(children:[for(var i=0;i<ts.length;i++)Padding(padding:const EdgeInsets.only(top:10),child:glass(Row(children:[SizedBox(width:85,child:Text(i==0?t('Today','আজ',l):weekday(ts[i],i,l),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700))),Icon(icon(code(cs[i])),color:const Color(0xFFF3D06B),size:28),const SizedBox(width:9),Expanded(child:Text(condition(code(cs[i]),l),style:const TextStyle(color:Colors.white60,fontSize:12))),Text('${n(mi[i],l,'°')} / ${n(ma[i],l,'°')}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold))]),pad:const EdgeInsets.symmetric(horizontal:13,vertical:12),r:17))]);}
}
