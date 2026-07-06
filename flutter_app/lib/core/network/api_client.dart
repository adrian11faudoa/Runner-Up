import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/app_config.dart';

class RunnerUpApiClient {
  static final RunnerUpApiClient _i=RunnerUpApiClient._();
  factory RunnerUpApiClient()=>_i;
  RunnerUpApiClient._();

  final _storage=const FlutterSecureStorage(aOptions:AndroidOptions(encryptedSharedPreferences:true));
  late final Dio _dio=_buildDio();

  Dio _buildDio() {
    final dio=Dio(BaseOptions(baseUrl:AppConfig.apiBaseUrl,connectTimeout:const Duration(seconds:10),receiveTimeout:const Duration(seconds:30),headers:{'Content-Type':'application/json','Accept':'application/json','X-App-Version':AppConfig.appVersion}));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest:(options,handler) async {
        final token=await _storage.read(key:'access_token');
        if(token!=null) options.headers['Authorization']='Bearer \$token';
        handler.next(options);
      },
      onError:(error,handler) async {
        if(error.response?.statusCode==401) {
          final refreshed=await _refreshToken();
          if(refreshed) {
            final token=await _storage.read(key:'access_token');
            error.requestOptions.headers['Authorization']='Bearer \$token';
            final r=await dio.fetch(error.requestOptions);
            handler.resolve(r); return;
          }
          await _storage.deleteAll();
        }
        handler.next(error);
      }
    ));
    return dio;
  }

  Future<bool> _refreshToken() async {
    try {
      final rt=await _storage.read(key:'refresh_token');
      if(rt==null) return false;
      final r=await Dio().post('\${AppConfig.apiBaseUrl}/auth/refresh',data:{'refresh_token':rt});
      await _storage.write(key:'access_token',value:r.data['access_token']);
      await _storage.write(key:'refresh_token',value:r.data['refresh_token']);
      return true;
    } catch(_) { return false; }
  }

  Dio get dio => _dio;

  Future<Map<String,dynamic>> login(String email,String password) async {
    final r=await _dio.post('/auth/login',data:{'email':email,'password':password});
    await _saveTokens(r.data); return r.data;
  }

  Future<Map<String,dynamic>> register({required String email,required String password,required String displayName,required bool gdprConsent,bool adConsent=false}) async {
    final r=await _dio.post('/auth/register',data:{'email':email,'password':password,'display_name':displayName,'gdpr_consent':gdprConsent,'ad_consent':adConsent});
    await _saveTokens(r.data); return r.data;
  }

  Future<Map<String,dynamic>> googleAuth(String idToken) async {
    final r=await _dio.post('/auth/google',data:{'id_token':idToken,'device_id':AppConfig.deviceId});
    await _saveTokens(r.data); return r.data;
  }

  Future<void> logout() async {
    try { final rt=await _storage.read(key:'refresh_token'); if(rt!=null) await _dio.post('/auth/logout',data:{'refresh_token':rt}); } catch(_) {}
    await _storage.deleteAll();
  }

  Future<void> _saveTokens(Map<String,dynamic> d) async {
    await _storage.write(key:'access_token',value:d['access_token']);
    await _storage.write(key:'refresh_token',value:d['refresh_token']);
  }

  Future<List<dynamic>> getWorkouts({String? activityType,DateTime? fromDate,int limit=20,int offset=0}) async {
    final r=await _dio.get('/workouts',queryParameters:{if(activityType!=null)'activity_type':activityType,if(fromDate!=null)'from_date':fromDate.toIso8601String(),'limit':limit,'offset':offset});
    return r.data as List;
  }

  Future<Map<String,dynamic>> createWorkout(Map<String,dynamic> workout) async {
    final r=await _dio.post('/workouts',data:workout); return r.data;
  }

  Future<Map<String,dynamic>> getSummary() async { final r=await _dio.get('/analytics/summary'); return r.data; }
  Future<Map<String,dynamic>> getTrends(String period) async { final r=await _dio.get('/analytics/trends',queryParameters:{'period':period}); return r.data; }
  Future<Map<String,dynamic>> getSubscriptionStatus() async { final r=await _dio.get('/payments/status'); return r.data; }
  Future<Map<String,dynamic>> getPricing() async { final r=await _dio.get('/payments/pricing'); return r.data; }
  Future<Map<String,dynamic>> syncPush(List<Map<String,dynamic>> items,String deviceId,DateTime? lastSyncAt) async {
    final r=await _dio.post('/sync/push',data:{'device_id':deviceId,'items':items,if(lastSyncAt!=null)'last_sync_at':lastSyncAt.toIso8601String()});
    return r.data;
  }
  Future<Map<String,dynamic>> syncPull({DateTime? since}) async {
    final r=await _dio.get('/sync/pull',queryParameters:{if(since!=null)'since':since.toIso8601String()});
    return r.data;
  }
  String cdnUrl(String key) => '\${AppConfig.cdnBaseUrl}/\$key';
}
