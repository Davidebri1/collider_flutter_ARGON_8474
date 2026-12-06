// What the store's request does when the address never answers. Made by mavis (2026-11-26).
//   dart run check_down.dart
import 'package:dio/dio.dart';

Future<void> main() async {
  final dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 10),
  ));
  final started = DateTime.now();
  try {
    await dio.get<String>('http://192.0.2.1:9/api/themes',
        options: Options(responseType: ResponseType.plain));
    print('answered: that address is not black-holed');
  } catch (e) {
    final secs = DateTime.now().difference(started).inMilliseconds / 1000;
    print('failed after ${secs.toStringAsFixed(1)} s with ${e.runtimeType}');
  }
}
