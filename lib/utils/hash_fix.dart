// lib/utils/hash_values_fix.dart
// Simple replacement for the removed `hashValues` function
int hashValues(Object? arg0, [Object? arg1, Object? arg2, Object? arg3, Object? arg4,
  Object? arg5, Object? arg6, Object? arg7, Object? arg8, Object? arg9]) {
  final values = <Object?>[
    arg0, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
  ].where((v) => v != null);
  return Object.hashAll(values);
}
