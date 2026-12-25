// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../play_url_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$VideoQualityItem {

 int get qn; String get desc; bool get isHardwareSupported; bool get isStreamAvailable; int get frameRate;
/// Create a copy of VideoQualityItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VideoQualityItemCopyWith<VideoQualityItem> get copyWith => _$VideoQualityItemCopyWithImpl<VideoQualityItem>(this as VideoQualityItem, _$identity);

  /// Serializes this VideoQualityItem to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as VideoQualityItem;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VideoQualityItem&&(identical(other.qn, _this.qn) || other.qn == _this.qn)&&(identical(other.desc, _this.desc) || other.desc == _this.desc)&&(identical(other.isHardwareSupported, _this.isHardwareSupported) || other.isHardwareSupported == _this.isHardwareSupported)&&(identical(other.isStreamAvailable, _this.isStreamAvailable) || other.isStreamAvailable == _this.isStreamAvailable)&&(identical(other.frameRate, _this.frameRate) || other.frameRate == _this.frameRate));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as VideoQualityItem;
  return Object.hash(runtimeType,_this.qn,_this.desc,_this.isHardwareSupported,_this.isStreamAvailable,_this.frameRate);
}

@override
String toString() {
  final _this = this as VideoQualityItem;
  return 'VideoQualityItem(qn: ${_this.qn}, desc: ${_this.desc}, isHardwareSupported: ${_this.isHardwareSupported}, isStreamAvailable: ${_this.isStreamAvailable}, frameRate: ${_this.frameRate})';
}


}

/// @nodoc
abstract mixin class $VideoQualityItemCopyWith<$Res>  {
  factory $VideoQualityItemCopyWith(VideoQualityItem value, $Res Function(VideoQualityItem) _then) = _$VideoQualityItemCopyWithImpl;
@useResult
$Res call({
 int qn, String desc, bool isHardwareSupported, bool isStreamAvailable, int frameRate
});




}
/// @nodoc
class _$VideoQualityItemCopyWithImpl<$Res>
    implements $VideoQualityItemCopyWith<$Res> {
  _$VideoQualityItemCopyWithImpl(this._self, this._then);

  final VideoQualityItem _self;
  final $Res Function(VideoQualityItem) _then;

/// Create a copy of VideoQualityItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? qn = null,Object? desc = null,Object? isHardwareSupported = null,Object? isStreamAvailable = null,Object? frameRate = null,}) {
  return _then(VideoQualityItem(
qn: null == qn ? _self.qn : qn // ignore: cast_nullable_to_non_nullable
as int,desc: null == desc ? _self.desc : desc // ignore: cast_nullable_to_non_nullable
as String,isHardwareSupported: null == isHardwareSupported ? _self.isHardwareSupported : isHardwareSupported // ignore: cast_nullable_to_non_nullable
as bool,isStreamAvailable: null == isStreamAvailable ? _self.isStreamAvailable : isStreamAvailable // ignore: cast_nullable_to_non_nullable
as bool,frameRate: null == frameRate ? _self.frameRate : frameRate // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [VideoQualityItem].
extension VideoQualityItemPatterns on VideoQualityItem {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VideoQualityItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VideoQualityItem() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VideoQualityItem value)  $default,){
final _that = this;
switch (_that) {
case _VideoQualityItem():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VideoQualityItem value)?  $default,){
final _that = this;
switch (_that) {
case _VideoQualityItem() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int qn,  String desc,  bool isHardwareSupported,  bool isStreamAvailable,  int frameRate)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VideoQualityItem() when $default != null:
return $default(_that.qn,_that.desc,_that.isHardwareSupported,_that.isStreamAvailable,_that.frameRate);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int qn,  String desc,  bool isHardwareSupported,  bool isStreamAvailable,  int frameRate)  $default,) {final _that = this;
switch (_that) {
case _VideoQualityItem():
return $default(_that.qn,_that.desc,_that.isHardwareSupported,_that.isStreamAvailable,_that.frameRate);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int qn,  String desc,  bool isHardwareSupported,  bool isStreamAvailable,  int frameRate)?  $default,) {final _that = this;
switch (_that) {
case _VideoQualityItem() when $default != null:
return $default(_that.qn,_that.desc,_that.isHardwareSupported,_that.isStreamAvailable,_that.frameRate);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _VideoQualityItem extends VideoQualityItem {
  const _VideoQualityItem({required this.qn, required this.desc, this.isHardwareSupported = true, this.isStreamAvailable = true, this.frameRate = 0}): super._();
  factory _VideoQualityItem.fromJson(Map<String, dynamic> json) => _$VideoQualityItemFromJson(json);

@override final  int qn;
@override final  String desc;
@override@JsonKey() final  bool isHardwareSupported;
@override@JsonKey() final  bool isStreamAvailable;
@override@JsonKey() final  int frameRate;

/// Create a copy of VideoQualityItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VideoQualityItemCopyWith<_VideoQualityItem> get copyWith => __$VideoQualityItemCopyWithImpl<_VideoQualityItem>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$VideoQualityItemToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VideoQualityItem&&(identical(other.qn, qn) || other.qn == qn)&&(identical(other.desc, desc) || other.desc == desc)&&(identical(other.isHardwareSupported, isHardwareSupported) || other.isHardwareSupported == isHardwareSupported)&&(identical(other.isStreamAvailable, isStreamAvailable) || other.isStreamAvailable == isStreamAvailable)&&(identical(other.frameRate, frameRate) || other.frameRate == frameRate));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,qn,desc,isHardwareSupported,isStreamAvailable,frameRate);
}

@override
String toString() {
    return 'VideoQualityItem(qn: $qn, desc: $desc, isHardwareSupported: $isHardwareSupported, isStreamAvailable: $isStreamAvailable, frameRate: $frameRate)';
}


}

/// @nodoc
abstract mixin class _$VideoQualityItemCopyWith<$Res> implements $VideoQualityItemCopyWith<$Res> {
  factory _$VideoQualityItemCopyWith(_VideoQualityItem value, $Res Function(_VideoQualityItem) _then) = __$VideoQualityItemCopyWithImpl;
@override @useResult
$Res call({
 int qn, String desc, bool isHardwareSupported, bool isStreamAvailable, int frameRate
});




}
/// @nodoc
class __$VideoQualityItemCopyWithImpl<$Res>
    implements _$VideoQualityItemCopyWith<$Res> {
  __$VideoQualityItemCopyWithImpl(this._self, this._then);

  final _VideoQualityItem _self;
  final $Res Function(_VideoQualityItem) _then;

/// Create a copy of VideoQualityItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? qn = null,Object? desc = null,Object? isHardwareSupported = null,Object? isStreamAvailable = null,Object? frameRate = null,}) {
  return _then(_VideoQualityItem(
qn: null == qn ? _self.qn : qn // ignore: cast_nullable_to_non_nullable
as int,desc: null == desc ? _self.desc : desc // ignore: cast_nullable_to_non_nullable
as String,isHardwareSupported: null == isHardwareSupported ? _self.isHardwareSupported : isHardwareSupported // ignore: cast_nullable_to_non_nullable
as bool,isStreamAvailable: null == isStreamAvailable ? _self.isStreamAvailable : isStreamAvailable // ignore: cast_nullable_to_non_nullable
as bool,frameRate: null == frameRate ? _self.frameRate : frameRate // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$VideoPlayInfo {

 String get bvid; int get cid; String get title; String get playUrl; List<String> get videoFallbackUrls; String get audioUrl; List<String> get audioFallbackUrls; int get currentQn; List<VideoQualityItem> get qualities; int get durationSeconds; int get width; int get height; bool get isPreview; int get previewStatus;
/// Create a copy of VideoPlayInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VideoPlayInfoCopyWith<VideoPlayInfo> get copyWith => _$VideoPlayInfoCopyWithImpl<VideoPlayInfo>(this as VideoPlayInfo, _$identity);

  /// Serializes this VideoPlayInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as VideoPlayInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VideoPlayInfo&&(identical(other.bvid, _this.bvid) || other.bvid == _this.bvid)&&(identical(other.cid, _this.cid) || other.cid == _this.cid)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.playUrl, _this.playUrl) || other.playUrl == _this.playUrl)&&const DeepCollectionEquality().equals(other.videoFallbackUrls, _this.videoFallbackUrls)&&(identical(other.audioUrl, _this.audioUrl) || other.audioUrl == _this.audioUrl)&&const DeepCollectionEquality().equals(other.audioFallbackUrls, _this.audioFallbackUrls)&&(identical(other.currentQn, _this.currentQn) || other.currentQn == _this.currentQn)&&const DeepCollectionEquality().equals(other.qualities, _this.qualities)&&(identical(other.durationSeconds, _this.durationSeconds) || other.durationSeconds == _this.durationSeconds)&&(identical(other.width, _this.width) || other.width == _this.width)&&(identical(other.height, _this.height) || other.height == _this.height)&&(identical(other.isPreview, _this.isPreview) || other.isPreview == _this.isPreview)&&(identical(other.previewStatus, _this.previewStatus) || other.previewStatus == _this.previewStatus));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as VideoPlayInfo;
  return Object.hash(runtimeType,_this.bvid,_this.cid,_this.title,_this.playUrl,const DeepCollectionEquality().hash(_this.videoFallbackUrls),_this.audioUrl,const DeepCollectionEquality().hash(_this.audioFallbackUrls),_this.currentQn,const DeepCollectionEquality().hash(_this.qualities),_this.durationSeconds,_this.width,_this.height,_this.isPreview,_this.previewStatus);
}

@override
String toString() {
  final _this = this as VideoPlayInfo;
  return 'VideoPlayInfo(bvid: ${_this.bvid}, cid: ${_this.cid}, title: ${_this.title}, playUrl: ${_this.playUrl}, videoFallbackUrls: ${_this.videoFallbackUrls}, audioUrl: ${_this.audioUrl}, audioFallbackUrls: ${_this.audioFallbackUrls}, currentQn: ${_this.currentQn}, qualities: ${_this.qualities}, durationSeconds: ${_this.durationSeconds}, width: ${_this.width}, height: ${_this.height}, isPreview: ${_this.isPreview}, previewStatus: ${_this.previewStatus})';
}


}

/// @nodoc
abstract mixin class $VideoPlayInfoCopyWith<$Res>  {
  factory $VideoPlayInfoCopyWith(VideoPlayInfo value, $Res Function(VideoPlayInfo) _then) = _$VideoPlayInfoCopyWithImpl;
@useResult
$Res call({
 String bvid, int cid, String title, String playUrl, List<String> videoFallbackUrls, String audioUrl, List<String> audioFallbackUrls, int currentQn, List<VideoQualityItem> qualities, int durationSeconds, int width, int height, bool isPreview, int previewStatus
});




}
/// @nodoc
class _$VideoPlayInfoCopyWithImpl<$Res>
    implements $VideoPlayInfoCopyWith<$Res> {
  _$VideoPlayInfoCopyWithImpl(this._self, this._then);

  final VideoPlayInfo _self;
  final $Res Function(VideoPlayInfo) _then;

/// Create a copy of VideoPlayInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? bvid = null,Object? cid = null,Object? title = null,Object? playUrl = null,Object? videoFallbackUrls = null,Object? audioUrl = null,Object? audioFallbackUrls = null,Object? currentQn = null,Object? qualities = null,Object? durationSeconds = null,Object? width = null,Object? height = null,Object? isPreview = null,Object? previewStatus = null,}) {
  return _then(VideoPlayInfo(
bvid: null == bvid ? _self.bvid : bvid // ignore: cast_nullable_to_non_nullable
as String,cid: null == cid ? _self.cid : cid // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,playUrl: null == playUrl ? _self.playUrl : playUrl // ignore: cast_nullable_to_non_nullable
as String,videoFallbackUrls: null == videoFallbackUrls ? _self.videoFallbackUrls : videoFallbackUrls // ignore: cast_nullable_to_non_nullable
as List<String>,audioUrl: null == audioUrl ? _self.audioUrl : audioUrl // ignore: cast_nullable_to_non_nullable
as String,audioFallbackUrls: null == audioFallbackUrls ? _self.audioFallbackUrls : audioFallbackUrls // ignore: cast_nullable_to_non_nullable
as List<String>,currentQn: null == currentQn ? _self.currentQn : currentQn // ignore: cast_nullable_to_non_nullable
as int,qualities: null == qualities ? _self.qualities : qualities // ignore: cast_nullable_to_non_nullable
as List<VideoQualityItem>,durationSeconds: null == durationSeconds ? _self.durationSeconds : durationSeconds // ignore: cast_nullable_to_non_nullable
as int,width: null == width ? _self.width : width // ignore: cast_nullable_to_non_nullable
as int,height: null == height ? _self.height : height // ignore: cast_nullable_to_non_nullable
as int,isPreview: null == isPreview ? _self.isPreview : isPreview // ignore: cast_nullable_to_non_nullable
as bool,previewStatus: null == previewStatus ? _self.previewStatus : previewStatus // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [VideoPlayInfo].
extension VideoPlayInfoPatterns on VideoPlayInfo {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VideoPlayInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VideoPlayInfo() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VideoPlayInfo value)  $default,){
final _that = this;
switch (_that) {
case _VideoPlayInfo():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VideoPlayInfo value)?  $default,){
final _that = this;
switch (_that) {
case _VideoPlayInfo() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String bvid,  int cid,  String title,  String playUrl,  List<String> videoFallbackUrls,  String audioUrl,  List<String> audioFallbackUrls,  int currentQn,  List<VideoQualityItem> qualities,  int durationSeconds,  int width,  int height,  bool isPreview,  int previewStatus)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VideoPlayInfo() when $default != null:
return $default(_that.bvid,_that.cid,_that.title,_that.playUrl,_that.videoFallbackUrls,_that.audioUrl,_that.audioFallbackUrls,_that.currentQn,_that.qualities,_that.durationSeconds,_that.width,_that.height,_that.isPreview,_that.previewStatus);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String bvid,  int cid,  String title,  String playUrl,  List<String> videoFallbackUrls,  String audioUrl,  List<String> audioFallbackUrls,  int currentQn,  List<VideoQualityItem> qualities,  int durationSeconds,  int width,  int height,  bool isPreview,  int previewStatus)  $default,) {final _that = this;
switch (_that) {
case _VideoPlayInfo():
return $default(_that.bvid,_that.cid,_that.title,_that.playUrl,_that.videoFallbackUrls,_that.audioUrl,_that.audioFallbackUrls,_that.currentQn,_that.qualities,_that.durationSeconds,_that.width,_that.height,_that.isPreview,_that.previewStatus);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String bvid,  int cid,  String title,  String playUrl,  List<String> videoFallbackUrls,  String audioUrl,  List<String> audioFallbackUrls,  int currentQn,  List<VideoQualityItem> qualities,  int durationSeconds,  int width,  int height,  bool isPreview,  int previewStatus)?  $default,) {final _that = this;
switch (_that) {
case _VideoPlayInfo() when $default != null:
return $default(_that.bvid,_that.cid,_that.title,_that.playUrl,_that.videoFallbackUrls,_that.audioUrl,_that.audioFallbackUrls,_that.currentQn,_that.qualities,_that.durationSeconds,_that.width,_that.height,_that.isPreview,_that.previewStatus);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _VideoPlayInfo implements VideoPlayInfo {
  const _VideoPlayInfo({this.bvid = '', this.cid = 0, this.title = '', this.playUrl = '',  List<String> videoFallbackUrls = const <String>[], this.audioUrl = '',  List<String> audioFallbackUrls = const <String>[], this.currentQn = 80,  List<VideoQualityItem> qualities = const <VideoQualityItem>[], this.durationSeconds = 0, this.width = 0, this.height = 0, this.isPreview = false, this.previewStatus = 0}): _videoFallbackUrls = videoFallbackUrls,_audioFallbackUrls = audioFallbackUrls,_qualities = qualities;
  factory _VideoPlayInfo.fromJson(Map<String, dynamic> json) => _$VideoPlayInfoFromJson(json);

@override@JsonKey() final  String bvid;
@override@JsonKey() final  int cid;
@override@JsonKey() final  String title;
@override@JsonKey() final  String playUrl;
 final  List<String> _videoFallbackUrls;
@override@JsonKey() List<String> get videoFallbackUrls {
  if (_videoFallbackUrls is EqualUnmodifiableListView) return _videoFallbackUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_videoFallbackUrls);
}

@override@JsonKey() final  String audioUrl;
 final  List<String> _audioFallbackUrls;
@override@JsonKey() List<String> get audioFallbackUrls {
  if (_audioFallbackUrls is EqualUnmodifiableListView) return _audioFallbackUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_audioFallbackUrls);
}

@override@JsonKey() final  int currentQn;
 final  List<VideoQualityItem> _qualities;
@override@JsonKey() List<VideoQualityItem> get qualities {
  if (_qualities is EqualUnmodifiableListView) return _qualities;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_qualities);
}

@override@JsonKey() final  int durationSeconds;
@override@JsonKey() final  int width;
@override@JsonKey() final  int height;
@override@JsonKey() final  bool isPreview;
@override@JsonKey() final  int previewStatus;

/// Create a copy of VideoPlayInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VideoPlayInfoCopyWith<_VideoPlayInfo> get copyWith => __$VideoPlayInfoCopyWithImpl<_VideoPlayInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$VideoPlayInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VideoPlayInfo&&(identical(other.bvid, bvid) || other.bvid == bvid)&&(identical(other.cid, cid) || other.cid == cid)&&(identical(other.title, title) || other.title == title)&&(identical(other.playUrl, playUrl) || other.playUrl == playUrl)&&const DeepCollectionEquality().equals(other.videoFallbackUrls, _videoFallbackUrls)&&(identical(other.audioUrl, audioUrl) || other.audioUrl == audioUrl)&&const DeepCollectionEquality().equals(other.audioFallbackUrls, _audioFallbackUrls)&&(identical(other.currentQn, currentQn) || other.currentQn == currentQn)&&const DeepCollectionEquality().equals(other.qualities, _qualities)&&(identical(other.durationSeconds, durationSeconds) || other.durationSeconds == durationSeconds)&&(identical(other.width, width) || other.width == width)&&(identical(other.height, height) || other.height == height)&&(identical(other.isPreview, isPreview) || other.isPreview == isPreview)&&(identical(other.previewStatus, previewStatus) || other.previewStatus == previewStatus));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,bvid,cid,title,playUrl,const DeepCollectionEquality().hash(_videoFallbackUrls),audioUrl,const DeepCollectionEquality().hash(_audioFallbackUrls),currentQn,const DeepCollectionEquality().hash(_qualities),durationSeconds,width,height,isPreview,previewStatus);
}

@override
String toString() {
    return 'VideoPlayInfo(bvid: $bvid, cid: $cid, title: $title, playUrl: $playUrl, videoFallbackUrls: $videoFallbackUrls, audioUrl: $audioUrl, audioFallbackUrls: $audioFallbackUrls, currentQn: $currentQn, qualities: $qualities, durationSeconds: $durationSeconds, width: $width, height: $height, isPreview: $isPreview, previewStatus: $previewStatus)';
}


}

/// @nodoc
abstract mixin class _$VideoPlayInfoCopyWith<$Res> implements $VideoPlayInfoCopyWith<$Res> {
  factory _$VideoPlayInfoCopyWith(_VideoPlayInfo value, $Res Function(_VideoPlayInfo) _then) = __$VideoPlayInfoCopyWithImpl;
@override @useResult
$Res call({
 String bvid, int cid, String title, String playUrl, List<String> videoFallbackUrls, String audioUrl, List<String> audioFallbackUrls, int currentQn, List<VideoQualityItem> qualities, int durationSeconds, int width, int height, bool isPreview, int previewStatus
});




}
/// @nodoc
class __$VideoPlayInfoCopyWithImpl<$Res>
    implements _$VideoPlayInfoCopyWith<$Res> {
  __$VideoPlayInfoCopyWithImpl(this._self, this._then);

  final _VideoPlayInfo _self;
  final $Res Function(_VideoPlayInfo) _then;

/// Create a copy of VideoPlayInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? bvid = null,Object? cid = null,Object? title = null,Object? playUrl = null,Object? videoFallbackUrls = null,Object? audioUrl = null,Object? audioFallbackUrls = null,Object? currentQn = null,Object? qualities = null,Object? durationSeconds = null,Object? width = null,Object? height = null,Object? isPreview = null,Object? previewStatus = null,}) {
  return _then(_VideoPlayInfo(
bvid: null == bvid ? _self.bvid : bvid // ignore: cast_nullable_to_non_nullable
as String,cid: null == cid ? _self.cid : cid // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,playUrl: null == playUrl ? _self.playUrl : playUrl // ignore: cast_nullable_to_non_nullable
as String,videoFallbackUrls: null == videoFallbackUrls ? _self._videoFallbackUrls : videoFallbackUrls // ignore: cast_nullable_to_non_nullable
as List<String>,audioUrl: null == audioUrl ? _self.audioUrl : audioUrl // ignore: cast_nullable_to_non_nullable
as String,audioFallbackUrls: null == audioFallbackUrls ? _self._audioFallbackUrls : audioFallbackUrls // ignore: cast_nullable_to_non_nullable
as List<String>,currentQn: null == currentQn ? _self.currentQn : currentQn // ignore: cast_nullable_to_non_nullable
as int,qualities: null == qualities ? _self._qualities : qualities // ignore: cast_nullable_to_non_nullable
as List<VideoQualityItem>,durationSeconds: null == durationSeconds ? _self.durationSeconds : durationSeconds // ignore: cast_nullable_to_non_nullable
as int,width: null == width ? _self.width : width // ignore: cast_nullable_to_non_nullable
as int,height: null == height ? _self.height : height // ignore: cast_nullable_to_non_nullable
as int,isPreview: null == isPreview ? _self.isPreview : isPreview // ignore: cast_nullable_to_non_nullable
as bool,previewStatus: null == previewStatus ? _self.previewStatus : previewStatus // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
