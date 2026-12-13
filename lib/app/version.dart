/// Version dieser Auralis-Ausgabe, z. B. „v0.1.42“ – dieselbe Nummer wie beim
/// Download auf GitHub. Wird beim Bauen gesetzt (`--dart-define=AURALIS_VERSION`).
const auralisVersion = String.fromEnvironment('AURALIS_VERSION', defaultValue: 'Testversion');
