// Ohne Browser gibt es keine Web-Share-Schnittstelle (Plattformen mit
// System-Teilen brauchen keine Prüfung).

/// `false`: hier ist kein Browser.
bool browserCanShare() => false;
