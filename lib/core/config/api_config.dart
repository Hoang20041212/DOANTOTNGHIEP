class ApiConfig {
  const ApiConfig._();

  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api/v1',
  );

  static const connectTimeout = Duration(seconds: 12);
  static const receiveTimeout = Duration(seconds: 20);
  static const sendTimeout = Duration(seconds: 20);

  static const wsScheme = String.fromEnvironment(
    'WS_SCHEME',
    defaultValue: 'ws',
  );
  static const wsHost = String.fromEnvironment(
    'WS_HOST',
    defaultValue: '127.0.0.1',
  );
  static const wsPort = int.fromEnvironment('WS_PORT', defaultValue: 8080);
  static const wsAppKey = String.fromEnvironment(
    'WS_APP_KEY',
    // Must match REVERB_APP_KEY in backend/.env. Override for non-local envs
    // with --dart-define=WS_APP_KEY=... .
    defaultValue: 'x0xrqxng9zbnofun27gk',
  );
}
