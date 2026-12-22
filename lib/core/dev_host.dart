/// This computer's name on the local network, so a real phone can reach the
/// API running here (on the phone itself, "localhost" is the phone).
/// Change it, or pass --dart-define=DEV_HOST=..., if your computer differs.
const devMacHost = String.fromEnvironment(
  'DEV_HOST',
  defaultValue: 'biokus-MacBook-Pro.local',
);
