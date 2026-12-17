/// Decodes the Heart Rate Measurement characteristic (0x2A37) of the standard
/// Bluetooth Heart Rate profile (service 0x180D).
///
/// Layout: byte 0 holds flags; bit 0 says whether the value is 8 or 16 bit.
/// Other flags (sensor contact, energy expended, RR intervals) follow the
/// value and are not needed here.
int? parseHeartRate(List<int> data) {
  if (data.length < 2) return null;

  final isSixteenBit = (data[0] & 0x01) != 0;
  if (isSixteenBit) {
    if (data.length < 3) return null;
    return data[1] | (data[2] << 8);
  }
  return data[1];
}

/// A plausible resting-to-maximum human range. Anything else (0 is sent when
/// the watch has no skin contact) is treated as "no reading".
bool isPlausibleHeartRate(int? bpm) => bpm != null && bpm >= 30 && bpm <= 240;
