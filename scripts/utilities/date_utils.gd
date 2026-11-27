class_name DateUtils
extends RefCounted
## Local-date helpers for the daily challenge.

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## Today's local date as "YYYY-MM-DD".
static func today() -> String:
	return Time.get_date_string_from_system()


static func previous_day(date: String) -> String:
	var unix := Time.get_unix_time_from_datetime_string(date + "T12:00:00")
	return Time.get_date_string_from_unix_time(unix - 86400)


## Stable non-zero seed for a date, identical on every device.
static func seed_for(date: String) -> int:
	var h := 1469598103
	for i in date.length():
		h = (h ^ date.unicode_at(i)) * 16777619
		h = h & 0x7fffffff
	return h + 1


## "2026-11-27" -> "Nov 27".
static func pretty(date: String) -> String:
	var parts := date.split("-")
	if parts.size() != 3:
		return date
	var m := clampi(parts[1].to_int(), 1, 12)
	return "%s %d" % [MONTHS[m - 1], parts[2].to_int()]
