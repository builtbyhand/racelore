class_name TrackRaceData
extends RefCounted

var start_line_transform: Transform3D = Transform3D.IDENTITY
var start_sample_idx: int = 0
var grid_transforms: Array[Transform3D] = []
var checkpoint_positions: Array[Vector3] = []
var road_samples: Array[Transform3D] = []
var shortcut_samples: Array[Transform3D] = []
var shortcut_fork_idx: int = 0
var shortcut_merge_idx: int = 0
var track_length: float = 0.0
