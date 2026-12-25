/// The server's rule: 7 to 15 digits, with an optional plus.
bool isPhone(String text) => RegExp(r'^\+?\d{7,15}$').hasMatch(text.replaceAll(RegExp(r'[ ()-]'), ''));
