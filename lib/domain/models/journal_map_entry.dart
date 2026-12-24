/// A geotagged journal entry displayed as a pin on the Journal Map screen.
class JournalMapEntry {
  const JournalMapEntry({
    required this.id,
    required this.title,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    this.preview,
    this.placeName = '',
    this.tags = const [],
  });

  final String id;
  final String title;
  final String? preview;
  final int timestamp;
  final double latitude;
  final double longitude;
  final String placeName;
  final List<String> tags;
}

/// One or more [JournalMapEntry] records sharing the same map location.
class JournalMapPinGroup {
  const JournalMapPinGroup({
    required this.groupKey,
    required this.latitude,
    required this.longitude,
    required this.placeName,
    required this.entries,
  });

  final String groupKey;
  final double latitude;
  final double longitude;
  final String placeName;
  final List<JournalMapEntry> entries;

  int get count => entries.length;
}

/// Returns true when [latitude] and [longitude] are finite WGS-84 coordinates.
bool isValidMapCoordinate(double? latitude, double? longitude) {
  if (latitude == null || longitude == null) return false;
  if (!latitude.isFinite || !longitude.isFinite) return false;
  return latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}

/// Precision multiplier (~11 m at the equator) used to group overlapping pins
/// recorded at the same location.
const int _coordinateBucketScale = 10000;

/// Stable bucket key for grouping overlapping coordinates.
String coordinateGroupKey(double latitude, double longitude) {
  final latBucket = (latitude * _coordinateBucketScale).round();
  final lngBucket = (longitude * _coordinateBucketScale).round();
  return '$latBucket,$lngBucket';
}

/// Groups geotagged [entries] that share the same rounded coordinate bucket.
///
/// Entries within each group are ordered newest-first, and groups are ordered
/// by their most recent entry timestamp descending.
List<JournalMapPinGroup> groupJournalMapEntries(
  Iterable<JournalMapEntry> entries,
) {
  final buckets = <String, List<JournalMapEntry>>{};
  for (final entry in entries) {
    if (!isValidMapCoordinate(entry.latitude, entry.longitude)) {
      continue;
    }
    final key = coordinateGroupKey(entry.latitude, entry.longitude);
    buckets.putIfAbsent(key, () => <JournalMapEntry>[]).add(entry);
  }

  final groups = <JournalMapPinGroup>[];
  for (final bucket in buckets.entries) {
    final bucketEntries = List<JournalMapEntry>.from(bucket.value)
      ..sort((a, b) {
        final cmp = b.timestamp.compareTo(a.timestamp);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });

    var latSum = 0.0;
    var lngSum = 0.0;
    String bestPlaceName = '';
    for (final entry in bucketEntries) {
      latSum += entry.latitude;
      lngSum += entry.longitude;
      if (bestPlaceName.isEmpty && entry.placeName.trim().isNotEmpty) {
        bestPlaceName = entry.placeName.trim();
      }
    }

    groups.add(
      JournalMapPinGroup(
        groupKey: bucket.key,
        latitude: latSum / bucketEntries.length,
        longitude: lngSum / bucketEntries.length,
        placeName: bestPlaceName,
        entries: List.unmodifiable(bucketEntries),
      ),
    );
  }

  groups.sort((a, b) {
    final cmp = b.entries.first.timestamp.compareTo(a.entries.first.timestamp);
    return cmp != 0 ? cmp : a.groupKey.compareTo(b.groupKey);
  });

  return List.unmodifiable(groups);
}
