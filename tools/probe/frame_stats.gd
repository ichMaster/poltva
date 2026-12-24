class_name FrameStats
extends RefCounted
## Averages and percentiles. Empty data gives NAN, so that nothing measured never looks
## like a time of zero.


static func average(values: PackedFloat64Array) -> float:
	if values.is_empty():
		return NAN
	var total: float = 0.0
	for value: float in values:
		total += value
	return total / values.size()


## Nearest rank: the smallest value that at least this share of all values does not
## exceed. It is always one of the values and is never interpolated downwards.
static func percentile(values: PackedFloat64Array, percent: float) -> float:
	if values.is_empty():
		return NAN
	var sorted: PackedFloat64Array = values.duplicate()
	sorted.sort()
	return sorted[_rank(sorted.size(), percent)]


static func median(values: PackedFloat64Array) -> float:
	if values.is_empty():
		return NAN
	var sorted: PackedFloat64Array = values.duplicate()
	sorted.sort()
	var middle: int = sorted.size() >> 1
	return sorted[middle] if sorted.size() % 2 == 1 else (sorted[middle - 1] + sorted[middle]) / 2.0


static func summary(values: PackedFloat64Array) -> Dictionary:
	var sorted: PackedFloat64Array = values.duplicate()
	sorted.sort()
	var empty: bool = sorted.is_empty()
	return {
		"average": average(sorted),
		"median": median(sorted),
		"p95": NAN if empty else sorted[_rank(sorted.size(), 95.0)],
		"p99": NAN if empty else sorted[_rank(sorted.size(), 99.0)],
		"max": NAN if empty else sorted[-1],
	}


static func _rank(size: int, percent: float) -> int:
	# The small amount keeps 99 % of 100 at rank 99 in spite of rounding.
	return clampi(ceili(percent * size / 100.0 - 1e-9) - 1, 0, size - 1)
