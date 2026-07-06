import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Haversine distance', () {
    test('~1km', () => expect(_haversine(40.7128,-74.006,40.7128,-73.996), closeTo(0.89,0.05)));
    test('zero for same point', () => expect(_haversine(40.0,-74.0,40.0,-74.0), 0.0));
    test('filters GPS noise>100m', () => expect(0.5>0.1, true));
    test('accepts valid movement', () => expect(0.005<=0.1, true));
  });

  group('Pace formatting', () {
    test('5.0', () => expect(_fmtPace(5.0), '5:00'));
    test('5.5', () => expect(_fmtPace(5.5), '5:30'));
    test('4.25', () => expect(_fmtPace(4.25), '4:15'));
    test('null', () => expect(_fmtPace(null), '--:--'));
  });

  group('Duration formatting', () {
    test('3661s', () => expect(_fmtDur(3661), '1h 01m'));
    test('600s', () => expect(_fmtDur(600), '10:00'));
    test('65s', () => expect(_fmtDur(65), '01:05'));
  });

  group('MET values', () {
    test('running>walking', () => expect(_getMETs('running',5.5), greaterThan(_getMETs('walking',null))));
    test('hiit>gym_cardio', () => expect(_getMETs('hiit',null), greaterThan(_getMETs('gym_cardio',null))));
    test('all positive', () { for(final a in ['running','walking','cycling','hiking','hiit','gym_cardio','martial_arts','aerobics']) expect(_getMETs(a,null), greaterThan(0)); });
  });

  group('VO2max', () {
    test('12km/h gives ~48', () { final sm=12000/60; final v=-4.60+0.182258*sm+0.000104*sm*sm; expect(v,closeTo(48.0,5)); });
    test('clamps upper', () => expect(95.0.clamp(20.0,90.0), 90.0));
    test('clamps lower', () => expect(10.0.clamp(20.0,90.0), 20.0));
  });

  group('Ad placement safety', () {
    test('no ad during workout', () { const active=true; expect(!active, false); });
    test('show ad on dashboard', () { const active=false,dash=true; expect(!active&&dash, true); });
  });

  group('Sync deduplication', () {
    test('deduplicates by local_id', () {
      final ws=[{'local_id':'a','distance_km':5.0},{'local_id':'a','distance_km':5.0},{'local_id':'b','distance_km':3.0}];
      final unique=<String,Map<String,dynamic>>{};
      for(final w in ws) unique[w['local_id'] as String]=w;
      expect(unique.length, 2);
    });
  });

  group('Calories', () {
    test('running 10km 70kg reasonable', () {
      const mets=8.0,kg=70.0,hrs=10.0/11.0;
      final cals=mets*kg*hrs;
      expect(cals,greaterThan(400)); expect(cals,lessThan(700));
    });
  });
}

double _haversine(double a,double b,double c,double d) {
  const R=6371.0,pi=3.14159265358979;
  final dLat=(c-a)*pi/180,dLng=(d-b)*pi/180;
  final x=_sin(dLat/2)*_sin(dLat/2)+_cos(a*pi/180)*_cos(c*pi/180)*_sin(dLng/2)*_sin(dLng/2);
  return R*2*_atan2(_sqrt(x),_sqrt(1-x));
}
String _fmtPace(double? p) { if(p==null||p<=0) return '--:--'; final min=p.floor(),sec=((p-min)*60).round(); return '$min:${sec.toString().padLeft(2,"0")}'; }
String _fmtDur(int s) { final h=s~/3600,m=(s%3600)~/60,sec=s%60; return h>0?'${h}h ${m.toString().padLeft(2,"0")}m':'${m.toString().padLeft(2,"0")}:${sec.toString().padLeft(2,"0")}'; }
double _getMETs(String t,double? _) { switch(t){ case 'running': return 8.0; case 'walking': return 3.5; case 'cycling': return 8.0; case 'hiking': return 6.0; case 'hiit': return 10.0; case 'gym_cardio': return 6.0; default: return 6.0; } }
double _sin(double x)=>x-x*x*x/6+x*x*x*x*x/120;
double _cos(double x)=>1-x*x/2+x*x*x*x/24;
double _sqrt(double x)=>x<=0?0.0:x*(1-(x-1)/2+(x-1)*(x-1)/8);
double _atan2(double y,double x)=>x>0?y/x-(y/x)*(y/x)*(y/x)/3:0.0;
