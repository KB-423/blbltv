// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../dynamic_feed_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DynamicAuthor implements DiagnosticableTreeMixin {

 int get mid; String get name; String get face; String get pubTime; String get pubAction; bool get isVip;
/// Create a copy of DynamicAuthor
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DynamicAuthorCopyWith<DynamicAuthor> get copyWith => _$DynamicAuthorCopyWithImpl<DynamicAuthor>(this as DynamicAuthor, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as DynamicAuthor;
  properties
    ..add(DiagnosticsProperty('type', 'DynamicAuthor'))
    ..add(DiagnosticsProperty('mid', _this.mid))..add(DiagnosticsProperty('name', _this.name))..add(DiagnosticsProperty('face', _this.face))..add(DiagnosticsProperty('pubTime', _this.pubTime))..add(DiagnosticsProperty('pubAction', _this.pubAction))..add(DiagnosticsProperty('isVip', _this.isVip));
}

@override
bool operator ==(Object other) {
  final _this = this as DynamicAuthor;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DynamicAuthor&&(identical(other.mid, _this.mid) || other.mid == _this.mid)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.face, _this.face) || other.face == _this.face)&&(identical(other.pubTime, _this.pubTime) || other.pubTime == _this.pubTime)&&(identical(other.pubAction, _this.pubAction) || other.pubAction == _this.pubAction)&&(identical(other.isVip, _this.isVip) || other.isVip == _this.isVip));
}


@override
int get hashCode {
  final _this = this as DynamicAuthor;
  return Object.hash(runtimeType,_this.mid,_this.name,_this.face,_this.pubTime,_this.pubAction,_this.isVip);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as DynamicAuthor;
  return 'DynamicAuthor(mid: ${_this.mid}, name: ${_this.name}, face: ${_this.face}, pubTime: ${_this.pubTime}, pubAction: ${_this.pubAction}, isVip: ${_this.isVip})';
}


}

/// @nodoc
abstract mixin class $DynamicAuthorCopyWith<$Res>  {
  factory $DynamicAuthorCopyWith(DynamicAuthor value, $Res Function(DynamicAuthor) _then) = _$DynamicAuthorCopyWithImpl;
@useResult
$Res call({
 int mid, String name, String face, String pubTime, String pubAction, bool isVip
});




}
/// @nodoc
class _$DynamicAuthorCopyWithImpl<$Res>
    implements $DynamicAuthorCopyWith<$Res> {
  _$DynamicAuthorCopyWithImpl(this._self, this._then);

  final DynamicAuthor _self;
  final $Res Function(DynamicAuthor) _then;

/// Create a copy of DynamicAuthor
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? mid = null,Object? name = null,Object? face = null,Object? pubTime = null,Object? pubAction = null,Object? isVip = null,}) {
  return _then(DynamicAuthor(
mid: null == mid ? _self.mid : mid // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,face: null == face ? _self.face : face // ignore: cast_nullable_to_non_nullable
as String,pubTime: null == pubTime ? _self.pubTime : pubTime // ignore: cast_nullable_to_non_nullable
as String,pubAction: null == pubAction ? _self.pubAction : pubAction // ignore: cast_nullable_to_non_nullable
as String,isVip: null == isVip ? _self.isVip : isVip // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [DynamicAuthor].
extension DynamicAuthorPatterns on DynamicAuthor {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DynamicAuthor value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DynamicAuthor() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DynamicAuthor value)  $default,){
final _that = this;
switch (_that) {
case _DynamicAuthor():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DynamicAuthor value)?  $default,){
final _that = this;
switch (_that) {
case _DynamicAuthor() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int mid,  String name,  String face,  String pubTime,  String pubAction,  bool isVip)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DynamicAuthor() when $default != null:
return $default(_that.mid,_that.name,_that.face,_that.pubTime,_that.pubAction,_that.isVip);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int mid,  String name,  String face,  String pubTime,  String pubAction,  bool isVip)  $default,) {final _that = this;
switch (_that) {
case _DynamicAuthor():
return $default(_that.mid,_that.name,_that.face,_that.pubTime,_that.pubAction,_that.isVip);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int mid,  String name,  String face,  String pubTime,  String pubAction,  bool isVip)?  $default,) {final _that = this;
switch (_that) {
case _DynamicAuthor() when $default != null:
return $default(_that.mid,_that.name,_that.face,_that.pubTime,_that.pubAction,_that.isVip);case _:
  return null;

}
}

}

/// @nodoc


class _DynamicAuthor with DiagnosticableTreeMixin implements DynamicAuthor {
  const _DynamicAuthor({this.mid = 0, this.name = '', this.face = '', this.pubTime = '', this.pubAction = '', this.isVip = false});
  

@override@JsonKey() final  int mid;
@override@JsonKey() final  String name;
@override@JsonKey() final  String face;
@override@JsonKey() final  String pubTime;
@override@JsonKey() final  String pubAction;
@override@JsonKey() final  bool isVip;

/// Create a copy of DynamicAuthor
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DynamicAuthorCopyWith<_DynamicAuthor> get copyWith => __$DynamicAuthorCopyWithImpl<_DynamicAuthor>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'DynamicAuthor'))
    ..add(DiagnosticsProperty('mid', mid))..add(DiagnosticsProperty('name', name))..add(DiagnosticsProperty('face', face))..add(DiagnosticsProperty('pubTime', pubTime))..add(DiagnosticsProperty('pubAction', pubAction))..add(DiagnosticsProperty('isVip', isVip));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DynamicAuthor&&(identical(other.mid, mid) || other.mid == mid)&&(identical(other.name, name) || other.name == name)&&(identical(other.face, face) || other.face == face)&&(identical(other.pubTime, pubTime) || other.pubTime == pubTime)&&(identical(other.pubAction, pubAction) || other.pubAction == pubAction)&&(identical(other.isVip, isVip) || other.isVip == isVip));
}


@override
int get hashCode {
    return Object.hash(runtimeType,mid,name,face,pubTime,pubAction,isVip);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'DynamicAuthor(mid: $mid, name: $name, face: $face, pubTime: $pubTime, pubAction: $pubAction, isVip: $isVip)';
}


}

/// @nodoc
abstract mixin class _$DynamicAuthorCopyWith<$Res> implements $DynamicAuthorCopyWith<$Res> {
  factory _$DynamicAuthorCopyWith(_DynamicAuthor value, $Res Function(_DynamicAuthor) _then) = __$DynamicAuthorCopyWithImpl;
@override @useResult
$Res call({
 int mid, String name, String face, String pubTime, String pubAction, bool isVip
});




}
/// @nodoc
class __$DynamicAuthorCopyWithImpl<$Res>
    implements _$DynamicAuthorCopyWith<$Res> {
  __$DynamicAuthorCopyWithImpl(this._self, this._then);

  final _DynamicAuthor _self;
  final $Res Function(_DynamicAuthor) _then;

/// Create a copy of DynamicAuthor
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? mid = null,Object? name = null,Object? face = null,Object? pubTime = null,Object? pubAction = null,Object? isVip = null,}) {
  return _then(_DynamicAuthor(
mid: null == mid ? _self.mid : mid // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,face: null == face ? _self.face : face // ignore: cast_nullable_to_non_nullable
as String,pubTime: null == pubTime ? _self.pubTime : pubTime // ignore: cast_nullable_to_non_nullable
as String,pubAction: null == pubAction ? _self.pubAction : pubAction // ignore: cast_nullable_to_non_nullable
as String,isVip: null == isVip ? _self.isVip : isVip // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$DynamicImage implements DiagnosticableTreeMixin {

 String get url; int get width; int get height;
/// Create a copy of DynamicImage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DynamicImageCopyWith<DynamicImage> get copyWith => _$DynamicImageCopyWithImpl<DynamicImage>(this as DynamicImage, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as DynamicImage;
  properties
    ..add(DiagnosticsProperty('type', 'DynamicImage'))
    ..add(DiagnosticsProperty('url', _this.url))..add(DiagnosticsProperty('width', _this.width))..add(DiagnosticsProperty('height', _this.height));
}

@override
bool operator ==(Object other) {
  final _this = this as DynamicImage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DynamicImage&&(identical(other.url, _this.url) || other.url == _this.url)&&(identical(other.width, _this.width) || other.width == _this.width)&&(identical(other.height, _this.height) || other.height == _this.height));
}


@override
int get hashCode {
  final _this = this as DynamicImage;
  return Object.hash(runtimeType,_this.url,_this.width,_this.height);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as DynamicImage;
  return 'DynamicImage(url: ${_this.url}, width: ${_this.width}, height: ${_this.height})';
}


}

/// @nodoc
abstract mixin class $DynamicImageCopyWith<$Res>  {
  factory $DynamicImageCopyWith(DynamicImage value, $Res Function(DynamicImage) _then) = _$DynamicImageCopyWithImpl;
@useResult
$Res call({
 String url, int width, int height
});




}
/// @nodoc
class _$DynamicImageCopyWithImpl<$Res>
    implements $DynamicImageCopyWith<$Res> {
  _$DynamicImageCopyWithImpl(this._self, this._then);

  final DynamicImage _self;
  final $Res Function(DynamicImage) _then;

/// Create a copy of DynamicImage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? url = null,Object? width = null,Object? height = null,}) {
  return _then(DynamicImage(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,width: null == width ? _self.width : width // ignore: cast_nullable_to_non_nullable
as int,height: null == height ? _self.height : height // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [DynamicImage].
extension DynamicImagePatterns on DynamicImage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DynamicImage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DynamicImage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DynamicImage value)  $default,){
final _that = this;
switch (_that) {
case _DynamicImage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DynamicImage value)?  $default,){
final _that = this;
switch (_that) {
case _DynamicImage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String url,  int width,  int height)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DynamicImage() when $default != null:
return $default(_that.url,_that.width,_that.height);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String url,  int width,  int height)  $default,) {final _that = this;
switch (_that) {
case _DynamicImage():
return $default(_that.url,_that.width,_that.height);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String url,  int width,  int height)?  $default,) {final _that = this;
switch (_that) {
case _DynamicImage() when $default != null:
return $default(_that.url,_that.width,_that.height);case _:
  return null;

}
}

}

/// @nodoc


class _DynamicImage with DiagnosticableTreeMixin implements DynamicImage {
  const _DynamicImage({this.url = '', this.width = 0, this.height = 0});
  

@override@JsonKey() final  String url;
@override@JsonKey() final  int width;
@override@JsonKey() final  int height;

/// Create a copy of DynamicImage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DynamicImageCopyWith<_DynamicImage> get copyWith => __$DynamicImageCopyWithImpl<_DynamicImage>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'DynamicImage'))
    ..add(DiagnosticsProperty('url', url))..add(DiagnosticsProperty('width', width))..add(DiagnosticsProperty('height', height));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DynamicImage&&(identical(other.url, url) || other.url == url)&&(identical(other.width, width) || other.width == width)&&(identical(other.height, height) || other.height == height));
}


@override
int get hashCode {
    return Object.hash(runtimeType,url,width,height);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'DynamicImage(url: $url, width: $width, height: $height)';
}


}

/// @nodoc
abstract mixin class _$DynamicImageCopyWith<$Res> implements $DynamicImageCopyWith<$Res> {
  factory _$DynamicImageCopyWith(_DynamicImage value, $Res Function(_DynamicImage) _then) = __$DynamicImageCopyWithImpl;
@override @useResult
$Res call({
 String url, int width, int height
});




}
/// @nodoc
class __$DynamicImageCopyWithImpl<$Res>
    implements _$DynamicImageCopyWith<$Res> {
  __$DynamicImageCopyWithImpl(this._self, this._then);

  final _DynamicImage _self;
  final $Res Function(_DynamicImage) _then;

/// Create a copy of DynamicImage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? url = null,Object? width = null,Object? height = null,}) {
  return _then(_DynamicImage(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,width: null == width ? _self.width : width // ignore: cast_nullable_to_non_nullable
as int,height: null == height ? _self.height : height // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$DynamicVideoAttachment implements DiagnosticableTreeMixin {

 String get bvid; int get seasonId; int get epId; String get title; String get cover; String get durationText; int get playCount; int get danmakuCount;
/// Create a copy of DynamicVideoAttachment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DynamicVideoAttachmentCopyWith<DynamicVideoAttachment> get copyWith => _$DynamicVideoAttachmentCopyWithImpl<DynamicVideoAttachment>(this as DynamicVideoAttachment, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as DynamicVideoAttachment;
  properties
    ..add(DiagnosticsProperty('type', 'DynamicVideoAttachment'))
    ..add(DiagnosticsProperty('bvid', _this.bvid))..add(DiagnosticsProperty('seasonId', _this.seasonId))..add(DiagnosticsProperty('epId', _this.epId))..add(DiagnosticsProperty('title', _this.title))..add(DiagnosticsProperty('cover', _this.cover))..add(DiagnosticsProperty('durationText', _this.durationText))..add(DiagnosticsProperty('playCount', _this.playCount))..add(DiagnosticsProperty('danmakuCount', _this.danmakuCount));
}

@override
bool operator ==(Object other) {
  final _this = this as DynamicVideoAttachment;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DynamicVideoAttachment&&(identical(other.bvid, _this.bvid) || other.bvid == _this.bvid)&&(identical(other.seasonId, _this.seasonId) || other.seasonId == _this.seasonId)&&(identical(other.epId, _this.epId) || other.epId == _this.epId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.cover, _this.cover) || other.cover == _this.cover)&&(identical(other.durationText, _this.durationText) || other.durationText == _this.durationText)&&(identical(other.playCount, _this.playCount) || other.playCount == _this.playCount)&&(identical(other.danmakuCount, _this.danmakuCount) || other.danmakuCount == _this.danmakuCount));
}


@override
int get hashCode {
  final _this = this as DynamicVideoAttachment;
  return Object.hash(runtimeType,_this.bvid,_this.seasonId,_this.epId,_this.title,_this.cover,_this.durationText,_this.playCount,_this.danmakuCount);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as DynamicVideoAttachment;
  return 'DynamicVideoAttachment(bvid: ${_this.bvid}, seasonId: ${_this.seasonId}, epId: ${_this.epId}, title: ${_this.title}, cover: ${_this.cover}, durationText: ${_this.durationText}, playCount: ${_this.playCount}, danmakuCount: ${_this.danmakuCount})';
}


}

/// @nodoc
abstract mixin class $DynamicVideoAttachmentCopyWith<$Res>  {
  factory $DynamicVideoAttachmentCopyWith(DynamicVideoAttachment value, $Res Function(DynamicVideoAttachment) _then) = _$DynamicVideoAttachmentCopyWithImpl;
@useResult
$Res call({
 String bvid, int seasonId, int epId, String title, String cover, String durationText, int playCount, int danmakuCount
});




}
/// @nodoc
class _$DynamicVideoAttachmentCopyWithImpl<$Res>
    implements $DynamicVideoAttachmentCopyWith<$Res> {
  _$DynamicVideoAttachmentCopyWithImpl(this._self, this._then);

  final DynamicVideoAttachment _self;
  final $Res Function(DynamicVideoAttachment) _then;

/// Create a copy of DynamicVideoAttachment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? bvid = null,Object? seasonId = null,Object? epId = null,Object? title = null,Object? cover = null,Object? durationText = null,Object? playCount = null,Object? danmakuCount = null,}) {
  return _then(DynamicVideoAttachment(
bvid: null == bvid ? _self.bvid : bvid // ignore: cast_nullable_to_non_nullable
as String,seasonId: null == seasonId ? _self.seasonId : seasonId // ignore: cast_nullable_to_non_nullable
as int,epId: null == epId ? _self.epId : epId // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,cover: null == cover ? _self.cover : cover // ignore: cast_nullable_to_non_nullable
as String,durationText: null == durationText ? _self.durationText : durationText // ignore: cast_nullable_to_non_nullable
as String,playCount: null == playCount ? _self.playCount : playCount // ignore: cast_nullable_to_non_nullable
as int,danmakuCount: null == danmakuCount ? _self.danmakuCount : danmakuCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [DynamicVideoAttachment].
extension DynamicVideoAttachmentPatterns on DynamicVideoAttachment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DynamicVideoAttachment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DynamicVideoAttachment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DynamicVideoAttachment value)  $default,){
final _that = this;
switch (_that) {
case _DynamicVideoAttachment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DynamicVideoAttachment value)?  $default,){
final _that = this;
switch (_that) {
case _DynamicVideoAttachment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String bvid,  int seasonId,  int epId,  String title,  String cover,  String durationText,  int playCount,  int danmakuCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DynamicVideoAttachment() when $default != null:
return $default(_that.bvid,_that.seasonId,_that.epId,_that.title,_that.cover,_that.durationText,_that.playCount,_that.danmakuCount);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String bvid,  int seasonId,  int epId,  String title,  String cover,  String durationText,  int playCount,  int danmakuCount)  $default,) {final _that = this;
switch (_that) {
case _DynamicVideoAttachment():
return $default(_that.bvid,_that.seasonId,_that.epId,_that.title,_that.cover,_that.durationText,_that.playCount,_that.danmakuCount);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String bvid,  int seasonId,  int epId,  String title,  String cover,  String durationText,  int playCount,  int danmakuCount)?  $default,) {final _that = this;
switch (_that) {
case _DynamicVideoAttachment() when $default != null:
return $default(_that.bvid,_that.seasonId,_that.epId,_that.title,_that.cover,_that.durationText,_that.playCount,_that.danmakuCount);case _:
  return null;

}
}

}

/// @nodoc


class _DynamicVideoAttachment with DiagnosticableTreeMixin implements DynamicVideoAttachment {
  const _DynamicVideoAttachment({this.bvid = '', this.seasonId = 0, this.epId = 0, this.title = '', this.cover = '', this.durationText = '', this.playCount = 0, this.danmakuCount = 0});
  

@override@JsonKey() final  String bvid;
@override@JsonKey() final  int seasonId;
@override@JsonKey() final  int epId;
@override@JsonKey() final  String title;
@override@JsonKey() final  String cover;
@override@JsonKey() final  String durationText;
@override@JsonKey() final  int playCount;
@override@JsonKey() final  int danmakuCount;

/// Create a copy of DynamicVideoAttachment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DynamicVideoAttachmentCopyWith<_DynamicVideoAttachment> get copyWith => __$DynamicVideoAttachmentCopyWithImpl<_DynamicVideoAttachment>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'DynamicVideoAttachment'))
    ..add(DiagnosticsProperty('bvid', bvid))..add(DiagnosticsProperty('seasonId', seasonId))..add(DiagnosticsProperty('epId', epId))..add(DiagnosticsProperty('title', title))..add(DiagnosticsProperty('cover', cover))..add(DiagnosticsProperty('durationText', durationText))..add(DiagnosticsProperty('playCount', playCount))..add(DiagnosticsProperty('danmakuCount', danmakuCount));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DynamicVideoAttachment&&(identical(other.bvid, bvid) || other.bvid == bvid)&&(identical(other.seasonId, seasonId) || other.seasonId == seasonId)&&(identical(other.epId, epId) || other.epId == epId)&&(identical(other.title, title) || other.title == title)&&(identical(other.cover, cover) || other.cover == cover)&&(identical(other.durationText, durationText) || other.durationText == durationText)&&(identical(other.playCount, playCount) || other.playCount == playCount)&&(identical(other.danmakuCount, danmakuCount) || other.danmakuCount == danmakuCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,bvid,seasonId,epId,title,cover,durationText,playCount,danmakuCount);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'DynamicVideoAttachment(bvid: $bvid, seasonId: $seasonId, epId: $epId, title: $title, cover: $cover, durationText: $durationText, playCount: $playCount, danmakuCount: $danmakuCount)';
}


}

/// @nodoc
abstract mixin class _$DynamicVideoAttachmentCopyWith<$Res> implements $DynamicVideoAttachmentCopyWith<$Res> {
  factory _$DynamicVideoAttachmentCopyWith(_DynamicVideoAttachment value, $Res Function(_DynamicVideoAttachment) _then) = __$DynamicVideoAttachmentCopyWithImpl;
@override @useResult
$Res call({
 String bvid, int seasonId, int epId, String title, String cover, String durationText, int playCount, int danmakuCount
});




}
/// @nodoc
class __$DynamicVideoAttachmentCopyWithImpl<$Res>
    implements _$DynamicVideoAttachmentCopyWith<$Res> {
  __$DynamicVideoAttachmentCopyWithImpl(this._self, this._then);

  final _DynamicVideoAttachment _self;
  final $Res Function(_DynamicVideoAttachment) _then;

/// Create a copy of DynamicVideoAttachment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? bvid = null,Object? seasonId = null,Object? epId = null,Object? title = null,Object? cover = null,Object? durationText = null,Object? playCount = null,Object? danmakuCount = null,}) {
  return _then(_DynamicVideoAttachment(
bvid: null == bvid ? _self.bvid : bvid // ignore: cast_nullable_to_non_nullable
as String,seasonId: null == seasonId ? _self.seasonId : seasonId // ignore: cast_nullable_to_non_nullable
as int,epId: null == epId ? _self.epId : epId // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,cover: null == cover ? _self.cover : cover // ignore: cast_nullable_to_non_nullable
as String,durationText: null == durationText ? _self.durationText : durationText // ignore: cast_nullable_to_non_nullable
as String,playCount: null == playCount ? _self.playCount : playCount // ignore: cast_nullable_to_non_nullable
as int,danmakuCount: null == danmakuCount ? _self.danmakuCount : danmakuCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$DynamicLiveAttachment implements DiagnosticableTreeMixin {

 int get roomId; String get title; String get cover; String get areaName; int get online;
/// Create a copy of DynamicLiveAttachment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DynamicLiveAttachmentCopyWith<DynamicLiveAttachment> get copyWith => _$DynamicLiveAttachmentCopyWithImpl<DynamicLiveAttachment>(this as DynamicLiveAttachment, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as DynamicLiveAttachment;
  properties
    ..add(DiagnosticsProperty('type', 'DynamicLiveAttachment'))
    ..add(DiagnosticsProperty('roomId', _this.roomId))..add(DiagnosticsProperty('title', _this.title))..add(DiagnosticsProperty('cover', _this.cover))..add(DiagnosticsProperty('areaName', _this.areaName))..add(DiagnosticsProperty('online', _this.online));
}

@override
bool operator ==(Object other) {
  final _this = this as DynamicLiveAttachment;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DynamicLiveAttachment&&(identical(other.roomId, _this.roomId) || other.roomId == _this.roomId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.cover, _this.cover) || other.cover == _this.cover)&&(identical(other.areaName, _this.areaName) || other.areaName == _this.areaName)&&(identical(other.online, _this.online) || other.online == _this.online));
}


@override
int get hashCode {
  final _this = this as DynamicLiveAttachment;
  return Object.hash(runtimeType,_this.roomId,_this.title,_this.cover,_this.areaName,_this.online);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as DynamicLiveAttachment;
  return 'DynamicLiveAttachment(roomId: ${_this.roomId}, title: ${_this.title}, cover: ${_this.cover}, areaName: ${_this.areaName}, online: ${_this.online})';
}


}

/// @nodoc
abstract mixin class $DynamicLiveAttachmentCopyWith<$Res>  {
  factory $DynamicLiveAttachmentCopyWith(DynamicLiveAttachment value, $Res Function(DynamicLiveAttachment) _then) = _$DynamicLiveAttachmentCopyWithImpl;
@useResult
$Res call({
 int roomId, String title, String cover, String areaName, int online
});




}
/// @nodoc
class _$DynamicLiveAttachmentCopyWithImpl<$Res>
    implements $DynamicLiveAttachmentCopyWith<$Res> {
  _$DynamicLiveAttachmentCopyWithImpl(this._self, this._then);

  final DynamicLiveAttachment _self;
  final $Res Function(DynamicLiveAttachment) _then;

/// Create a copy of DynamicLiveAttachment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? roomId = null,Object? title = null,Object? cover = null,Object? areaName = null,Object? online = null,}) {
  return _then(DynamicLiveAttachment(
roomId: null == roomId ? _self.roomId : roomId // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,cover: null == cover ? _self.cover : cover // ignore: cast_nullable_to_non_nullable
as String,areaName: null == areaName ? _self.areaName : areaName // ignore: cast_nullable_to_non_nullable
as String,online: null == online ? _self.online : online // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [DynamicLiveAttachment].
extension DynamicLiveAttachmentPatterns on DynamicLiveAttachment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DynamicLiveAttachment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DynamicLiveAttachment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DynamicLiveAttachment value)  $default,){
final _that = this;
switch (_that) {
case _DynamicLiveAttachment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DynamicLiveAttachment value)?  $default,){
final _that = this;
switch (_that) {
case _DynamicLiveAttachment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int roomId,  String title,  String cover,  String areaName,  int online)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DynamicLiveAttachment() when $default != null:
return $default(_that.roomId,_that.title,_that.cover,_that.areaName,_that.online);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int roomId,  String title,  String cover,  String areaName,  int online)  $default,) {final _that = this;
switch (_that) {
case _DynamicLiveAttachment():
return $default(_that.roomId,_that.title,_that.cover,_that.areaName,_that.online);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int roomId,  String title,  String cover,  String areaName,  int online)?  $default,) {final _that = this;
switch (_that) {
case _DynamicLiveAttachment() when $default != null:
return $default(_that.roomId,_that.title,_that.cover,_that.areaName,_that.online);case _:
  return null;

}
}

}

/// @nodoc


class _DynamicLiveAttachment with DiagnosticableTreeMixin implements DynamicLiveAttachment {
  const _DynamicLiveAttachment({this.roomId = 0, this.title = '', this.cover = '', this.areaName = '', this.online = 0});
  

@override@JsonKey() final  int roomId;
@override@JsonKey() final  String title;
@override@JsonKey() final  String cover;
@override@JsonKey() final  String areaName;
@override@JsonKey() final  int online;

/// Create a copy of DynamicLiveAttachment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DynamicLiveAttachmentCopyWith<_DynamicLiveAttachment> get copyWith => __$DynamicLiveAttachmentCopyWithImpl<_DynamicLiveAttachment>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'DynamicLiveAttachment'))
    ..add(DiagnosticsProperty('roomId', roomId))..add(DiagnosticsProperty('title', title))..add(DiagnosticsProperty('cover', cover))..add(DiagnosticsProperty('areaName', areaName))..add(DiagnosticsProperty('online', online));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DynamicLiveAttachment&&(identical(other.roomId, roomId) || other.roomId == roomId)&&(identical(other.title, title) || other.title == title)&&(identical(other.cover, cover) || other.cover == cover)&&(identical(other.areaName, areaName) || other.areaName == areaName)&&(identical(other.online, online) || other.online == online));
}


@override
int get hashCode {
    return Object.hash(runtimeType,roomId,title,cover,areaName,online);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'DynamicLiveAttachment(roomId: $roomId, title: $title, cover: $cover, areaName: $areaName, online: $online)';
}


}

/// @nodoc
abstract mixin class _$DynamicLiveAttachmentCopyWith<$Res> implements $DynamicLiveAttachmentCopyWith<$Res> {
  factory _$DynamicLiveAttachmentCopyWith(_DynamicLiveAttachment value, $Res Function(_DynamicLiveAttachment) _then) = __$DynamicLiveAttachmentCopyWithImpl;
@override @useResult
$Res call({
 int roomId, String title, String cover, String areaName, int online
});




}
/// @nodoc
class __$DynamicLiveAttachmentCopyWithImpl<$Res>
    implements _$DynamicLiveAttachmentCopyWith<$Res> {
  __$DynamicLiveAttachmentCopyWithImpl(this._self, this._then);

  final _DynamicLiveAttachment _self;
  final $Res Function(_DynamicLiveAttachment) _then;

/// Create a copy of DynamicLiveAttachment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? roomId = null,Object? title = null,Object? cover = null,Object? areaName = null,Object? online = null,}) {
  return _then(_DynamicLiveAttachment(
roomId: null == roomId ? _self.roomId : roomId // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,cover: null == cover ? _self.cover : cover // ignore: cast_nullable_to_non_nullable
as String,areaName: null == areaName ? _self.areaName : areaName // ignore: cast_nullable_to_non_nullable
as String,online: null == online ? _self.online : online // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$DynamicFeedItem implements DiagnosticableTreeMixin {

 String get id; String get type; DynamicCardKind get kind; DynamicAuthor? get author; String get description; String get articleTitle; String get topic; List<DynamicImage> get images; DynamicVideoAttachment? get video; DynamicLiveAttachment? get live; DynamicAuthor? get originalAuthor; String get originalDescription; DynamicFeedItem? get originalItem; String get commentIdStr; int get commentType; int get commentCount; int get forwardCount; int get likeCount; int get publishedAt;
/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DynamicFeedItemCopyWith<DynamicFeedItem> get copyWith => _$DynamicFeedItemCopyWithImpl<DynamicFeedItem>(this as DynamicFeedItem, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as DynamicFeedItem;
  properties
    ..add(DiagnosticsProperty('type', 'DynamicFeedItem'))
    ..add(DiagnosticsProperty('id', _this.id))..add(DiagnosticsProperty('type', _this.type))..add(DiagnosticsProperty('kind', _this.kind))..add(DiagnosticsProperty('author', _this.author))..add(DiagnosticsProperty('description', _this.description))..add(DiagnosticsProperty('articleTitle', _this.articleTitle))..add(DiagnosticsProperty('topic', _this.topic))..add(DiagnosticsProperty('images', _this.images))..add(DiagnosticsProperty('video', _this.video))..add(DiagnosticsProperty('live', _this.live))..add(DiagnosticsProperty('originalAuthor', _this.originalAuthor))..add(DiagnosticsProperty('originalDescription', _this.originalDescription))..add(DiagnosticsProperty('originalItem', _this.originalItem))..add(DiagnosticsProperty('commentIdStr', _this.commentIdStr))..add(DiagnosticsProperty('commentType', _this.commentType))..add(DiagnosticsProperty('commentCount', _this.commentCount))..add(DiagnosticsProperty('forwardCount', _this.forwardCount))..add(DiagnosticsProperty('likeCount', _this.likeCount))..add(DiagnosticsProperty('publishedAt', _this.publishedAt));
}

@override
bool operator ==(Object other) {
  final _this = this as DynamicFeedItem;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DynamicFeedItem&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.author, _this.author) || other.author == _this.author)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.articleTitle, _this.articleTitle) || other.articleTitle == _this.articleTitle)&&(identical(other.topic, _this.topic) || other.topic == _this.topic)&&const DeepCollectionEquality().equals(other.images, _this.images)&&(identical(other.video, _this.video) || other.video == _this.video)&&(identical(other.live, _this.live) || other.live == _this.live)&&(identical(other.originalAuthor, _this.originalAuthor) || other.originalAuthor == _this.originalAuthor)&&(identical(other.originalDescription, _this.originalDescription) || other.originalDescription == _this.originalDescription)&&(identical(other.originalItem, _this.originalItem) || other.originalItem == _this.originalItem)&&(identical(other.commentIdStr, _this.commentIdStr) || other.commentIdStr == _this.commentIdStr)&&(identical(other.commentType, _this.commentType) || other.commentType == _this.commentType)&&(identical(other.commentCount, _this.commentCount) || other.commentCount == _this.commentCount)&&(identical(other.forwardCount, _this.forwardCount) || other.forwardCount == _this.forwardCount)&&(identical(other.likeCount, _this.likeCount) || other.likeCount == _this.likeCount)&&(identical(other.publishedAt, _this.publishedAt) || other.publishedAt == _this.publishedAt));
}


@override
int get hashCode {
  final _this = this as DynamicFeedItem;
  return Object.hashAll([runtimeType,_this.id,_this.type,_this.kind,_this.author,_this.description,_this.articleTitle,_this.topic,const DeepCollectionEquality().hash(_this.images),_this.video,_this.live,_this.originalAuthor,_this.originalDescription,_this.originalItem,_this.commentIdStr,_this.commentType,_this.commentCount,_this.forwardCount,_this.likeCount,_this.publishedAt]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as DynamicFeedItem;
  return 'DynamicFeedItem(id: ${_this.id}, type: ${_this.type}, kind: ${_this.kind}, author: ${_this.author}, description: ${_this.description}, articleTitle: ${_this.articleTitle}, topic: ${_this.topic}, images: ${_this.images}, video: ${_this.video}, live: ${_this.live}, originalAuthor: ${_this.originalAuthor}, originalDescription: ${_this.originalDescription}, originalItem: ${_this.originalItem}, commentIdStr: ${_this.commentIdStr}, commentType: ${_this.commentType}, commentCount: ${_this.commentCount}, forwardCount: ${_this.forwardCount}, likeCount: ${_this.likeCount}, publishedAt: ${_this.publishedAt})';
}


}

/// @nodoc
abstract mixin class $DynamicFeedItemCopyWith<$Res>  {
  factory $DynamicFeedItemCopyWith(DynamicFeedItem value, $Res Function(DynamicFeedItem) _then) = _$DynamicFeedItemCopyWithImpl;
@useResult
$Res call({
 String id, String type, DynamicCardKind kind, DynamicAuthor? author, String description, String articleTitle, String topic, List<DynamicImage> images, DynamicVideoAttachment? video, DynamicLiveAttachment? live, DynamicAuthor? originalAuthor, String originalDescription, DynamicFeedItem? originalItem, String commentIdStr, int commentType, int commentCount, int forwardCount, int likeCount, int publishedAt
});


$DynamicAuthorCopyWith<$Res>? get author;$DynamicVideoAttachmentCopyWith<$Res>? get video;$DynamicLiveAttachmentCopyWith<$Res>? get live;$DynamicAuthorCopyWith<$Res>? get originalAuthor;$DynamicFeedItemCopyWith<$Res>? get originalItem;

}
/// @nodoc
class _$DynamicFeedItemCopyWithImpl<$Res>
    implements $DynamicFeedItemCopyWith<$Res> {
  _$DynamicFeedItemCopyWithImpl(this._self, this._then);

  final DynamicFeedItem _self;
  final $Res Function(DynamicFeedItem) _then;

/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? type = null,Object? kind = null,Object? author = freezed,Object? description = null,Object? articleTitle = null,Object? topic = null,Object? images = null,Object? video = freezed,Object? live = freezed,Object? originalAuthor = freezed,Object? originalDescription = null,Object? originalItem = freezed,Object? commentIdStr = null,Object? commentType = null,Object? commentCount = null,Object? forwardCount = null,Object? likeCount = null,Object? publishedAt = null,}) {
  return _then(DynamicFeedItem(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as DynamicCardKind,author: freezed == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as DynamicAuthor?,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,articleTitle: null == articleTitle ? _self.articleTitle : articleTitle // ignore: cast_nullable_to_non_nullable
as String,topic: null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,images: null == images ? _self.images : images // ignore: cast_nullable_to_non_nullable
as List<DynamicImage>,video: freezed == video ? _self.video : video // ignore: cast_nullable_to_non_nullable
as DynamicVideoAttachment?,live: freezed == live ? _self.live : live // ignore: cast_nullable_to_non_nullable
as DynamicLiveAttachment?,originalAuthor: freezed == originalAuthor ? _self.originalAuthor : originalAuthor // ignore: cast_nullable_to_non_nullable
as DynamicAuthor?,originalDescription: null == originalDescription ? _self.originalDescription : originalDescription // ignore: cast_nullable_to_non_nullable
as String,originalItem: freezed == originalItem ? _self.originalItem : originalItem // ignore: cast_nullable_to_non_nullable
as DynamicFeedItem?,commentIdStr: null == commentIdStr ? _self.commentIdStr : commentIdStr // ignore: cast_nullable_to_non_nullable
as String,commentType: null == commentType ? _self.commentType : commentType // ignore: cast_nullable_to_non_nullable
as int,commentCount: null == commentCount ? _self.commentCount : commentCount // ignore: cast_nullable_to_non_nullable
as int,forwardCount: null == forwardCount ? _self.forwardCount : forwardCount // ignore: cast_nullable_to_non_nullable
as int,likeCount: null == likeCount ? _self.likeCount : likeCount // ignore: cast_nullable_to_non_nullable
as int,publishedAt: null == publishedAt ? _self.publishedAt : publishedAt // ignore: cast_nullable_to_non_nullable
as int,
  ));
}
/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicAuthorCopyWith<$Res>? get author {
    if (_self.author == null) {
    return null;
  }

  return $DynamicAuthorCopyWith<$Res>(_self.author!, (value) {
    return _then(_self.copyWith(author: value));
  });
}/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicVideoAttachmentCopyWith<$Res>? get video {
    if (_self.video == null) {
    return null;
  }

  return $DynamicVideoAttachmentCopyWith<$Res>(_self.video!, (value) {
    return _then(_self.copyWith(video: value));
  });
}/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicLiveAttachmentCopyWith<$Res>? get live {
    if (_self.live == null) {
    return null;
  }

  return $DynamicLiveAttachmentCopyWith<$Res>(_self.live!, (value) {
    return _then(_self.copyWith(live: value));
  });
}/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicAuthorCopyWith<$Res>? get originalAuthor {
    if (_self.originalAuthor == null) {
    return null;
  }

  return $DynamicAuthorCopyWith<$Res>(_self.originalAuthor!, (value) {
    return _then(_self.copyWith(originalAuthor: value));
  });
}/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicFeedItemCopyWith<$Res>? get originalItem {
    if (_self.originalItem == null) {
    return null;
  }

  return $DynamicFeedItemCopyWith<$Res>(_self.originalItem!, (value) {
    return _then(_self.copyWith(originalItem: value));
  });
}
}


/// Adds pattern-matching-related methods to [DynamicFeedItem].
extension DynamicFeedItemPatterns on DynamicFeedItem {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DynamicFeedItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DynamicFeedItem() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DynamicFeedItem value)  $default,){
final _that = this;
switch (_that) {
case _DynamicFeedItem():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DynamicFeedItem value)?  $default,){
final _that = this;
switch (_that) {
case _DynamicFeedItem() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String type,  DynamicCardKind kind,  DynamicAuthor? author,  String description,  String articleTitle,  String topic,  List<DynamicImage> images,  DynamicVideoAttachment? video,  DynamicLiveAttachment? live,  DynamicAuthor? originalAuthor,  String originalDescription,  DynamicFeedItem? originalItem,  String commentIdStr,  int commentType,  int commentCount,  int forwardCount,  int likeCount,  int publishedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DynamicFeedItem() when $default != null:
return $default(_that.id,_that.type,_that.kind,_that.author,_that.description,_that.articleTitle,_that.topic,_that.images,_that.video,_that.live,_that.originalAuthor,_that.originalDescription,_that.originalItem,_that.commentIdStr,_that.commentType,_that.commentCount,_that.forwardCount,_that.likeCount,_that.publishedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String type,  DynamicCardKind kind,  DynamicAuthor? author,  String description,  String articleTitle,  String topic,  List<DynamicImage> images,  DynamicVideoAttachment? video,  DynamicLiveAttachment? live,  DynamicAuthor? originalAuthor,  String originalDescription,  DynamicFeedItem? originalItem,  String commentIdStr,  int commentType,  int commentCount,  int forwardCount,  int likeCount,  int publishedAt)  $default,) {final _that = this;
switch (_that) {
case _DynamicFeedItem():
return $default(_that.id,_that.type,_that.kind,_that.author,_that.description,_that.articleTitle,_that.topic,_that.images,_that.video,_that.live,_that.originalAuthor,_that.originalDescription,_that.originalItem,_that.commentIdStr,_that.commentType,_that.commentCount,_that.forwardCount,_that.likeCount,_that.publishedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String type,  DynamicCardKind kind,  DynamicAuthor? author,  String description,  String articleTitle,  String topic,  List<DynamicImage> images,  DynamicVideoAttachment? video,  DynamicLiveAttachment? live,  DynamicAuthor? originalAuthor,  String originalDescription,  DynamicFeedItem? originalItem,  String commentIdStr,  int commentType,  int commentCount,  int forwardCount,  int likeCount,  int publishedAt)?  $default,) {final _that = this;
switch (_that) {
case _DynamicFeedItem() when $default != null:
return $default(_that.id,_that.type,_that.kind,_that.author,_that.description,_that.articleTitle,_that.topic,_that.images,_that.video,_that.live,_that.originalAuthor,_that.originalDescription,_that.originalItem,_that.commentIdStr,_that.commentType,_that.commentCount,_that.forwardCount,_that.likeCount,_that.publishedAt);case _:
  return null;

}
}

}

/// @nodoc


class _DynamicFeedItem extends DynamicFeedItem with DiagnosticableTreeMixin {
  const _DynamicFeedItem({this.id = '', this.type = '', this.kind = DynamicCardKind.unknown, this.author, this.description = '', this.articleTitle = '', this.topic = '',  List<DynamicImage> images = const <DynamicImage>[], this.video, this.live, this.originalAuthor, this.originalDescription = '', this.originalItem, this.commentIdStr = '', this.commentType = 0, this.commentCount = 0, this.forwardCount = 0, this.likeCount = 0, this.publishedAt = 0}): _images = images,super._();
  

@override@JsonKey() final  String id;
@override@JsonKey() final  String type;
@override@JsonKey() final  DynamicCardKind kind;
@override final  DynamicAuthor? author;
@override@JsonKey() final  String description;
@override@JsonKey() final  String articleTitle;
@override@JsonKey() final  String topic;
 final  List<DynamicImage> _images;
@override@JsonKey() List<DynamicImage> get images {
  if (_images is EqualUnmodifiableListView) return _images;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_images);
}

@override final  DynamicVideoAttachment? video;
@override final  DynamicLiveAttachment? live;
@override final  DynamicAuthor? originalAuthor;
@override@JsonKey() final  String originalDescription;
@override final  DynamicFeedItem? originalItem;
@override@JsonKey() final  String commentIdStr;
@override@JsonKey() final  int commentType;
@override@JsonKey() final  int commentCount;
@override@JsonKey() final  int forwardCount;
@override@JsonKey() final  int likeCount;
@override@JsonKey() final  int publishedAt;

/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DynamicFeedItemCopyWith<_DynamicFeedItem> get copyWith => __$DynamicFeedItemCopyWithImpl<_DynamicFeedItem>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'DynamicFeedItem'))
    ..add(DiagnosticsProperty('id', id))..add(DiagnosticsProperty('type', type))..add(DiagnosticsProperty('kind', kind))..add(DiagnosticsProperty('author', author))..add(DiagnosticsProperty('description', description))..add(DiagnosticsProperty('articleTitle', articleTitle))..add(DiagnosticsProperty('topic', topic))..add(DiagnosticsProperty('images', images))..add(DiagnosticsProperty('video', video))..add(DiagnosticsProperty('live', live))..add(DiagnosticsProperty('originalAuthor', originalAuthor))..add(DiagnosticsProperty('originalDescription', originalDescription))..add(DiagnosticsProperty('originalItem', originalItem))..add(DiagnosticsProperty('commentIdStr', commentIdStr))..add(DiagnosticsProperty('commentType', commentType))..add(DiagnosticsProperty('commentCount', commentCount))..add(DiagnosticsProperty('forwardCount', forwardCount))..add(DiagnosticsProperty('likeCount', likeCount))..add(DiagnosticsProperty('publishedAt', publishedAt));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DynamicFeedItem&&(identical(other.id, id) || other.id == id)&&(identical(other.type, type) || other.type == type)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.author, author) || other.author == author)&&(identical(other.description, description) || other.description == description)&&(identical(other.articleTitle, articleTitle) || other.articleTitle == articleTitle)&&(identical(other.topic, topic) || other.topic == topic)&&const DeepCollectionEquality().equals(other.images, _images)&&(identical(other.video, video) || other.video == video)&&(identical(other.live, live) || other.live == live)&&(identical(other.originalAuthor, originalAuthor) || other.originalAuthor == originalAuthor)&&(identical(other.originalDescription, originalDescription) || other.originalDescription == originalDescription)&&(identical(other.originalItem, originalItem) || other.originalItem == originalItem)&&(identical(other.commentIdStr, commentIdStr) || other.commentIdStr == commentIdStr)&&(identical(other.commentType, commentType) || other.commentType == commentType)&&(identical(other.commentCount, commentCount) || other.commentCount == commentCount)&&(identical(other.forwardCount, forwardCount) || other.forwardCount == forwardCount)&&(identical(other.likeCount, likeCount) || other.likeCount == likeCount)&&(identical(other.publishedAt, publishedAt) || other.publishedAt == publishedAt));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,id,type,kind,author,description,articleTitle,topic,const DeepCollectionEquality().hash(_images),video,live,originalAuthor,originalDescription,originalItem,commentIdStr,commentType,commentCount,forwardCount,likeCount,publishedAt]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'DynamicFeedItem(id: $id, type: $type, kind: $kind, author: $author, description: $description, articleTitle: $articleTitle, topic: $topic, images: $images, video: $video, live: $live, originalAuthor: $originalAuthor, originalDescription: $originalDescription, originalItem: $originalItem, commentIdStr: $commentIdStr, commentType: $commentType, commentCount: $commentCount, forwardCount: $forwardCount, likeCount: $likeCount, publishedAt: $publishedAt)';
}


}

/// @nodoc
abstract mixin class _$DynamicFeedItemCopyWith<$Res> implements $DynamicFeedItemCopyWith<$Res> {
  factory _$DynamicFeedItemCopyWith(_DynamicFeedItem value, $Res Function(_DynamicFeedItem) _then) = __$DynamicFeedItemCopyWithImpl;
@override @useResult
$Res call({
 String id, String type, DynamicCardKind kind, DynamicAuthor? author, String description, String articleTitle, String topic, List<DynamicImage> images, DynamicVideoAttachment? video, DynamicLiveAttachment? live, DynamicAuthor? originalAuthor, String originalDescription, DynamicFeedItem? originalItem, String commentIdStr, int commentType, int commentCount, int forwardCount, int likeCount, int publishedAt
});


@override $DynamicAuthorCopyWith<$Res>? get author;@override $DynamicVideoAttachmentCopyWith<$Res>? get video;@override $DynamicLiveAttachmentCopyWith<$Res>? get live;@override $DynamicAuthorCopyWith<$Res>? get originalAuthor;@override $DynamicFeedItemCopyWith<$Res>? get originalItem;

}
/// @nodoc
class __$DynamicFeedItemCopyWithImpl<$Res>
    implements _$DynamicFeedItemCopyWith<$Res> {
  __$DynamicFeedItemCopyWithImpl(this._self, this._then);

  final _DynamicFeedItem _self;
  final $Res Function(_DynamicFeedItem) _then;

/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? type = null,Object? kind = null,Object? author = freezed,Object? description = null,Object? articleTitle = null,Object? topic = null,Object? images = null,Object? video = freezed,Object? live = freezed,Object? originalAuthor = freezed,Object? originalDescription = null,Object? originalItem = freezed,Object? commentIdStr = null,Object? commentType = null,Object? commentCount = null,Object? forwardCount = null,Object? likeCount = null,Object? publishedAt = null,}) {
  return _then(_DynamicFeedItem(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as DynamicCardKind,author: freezed == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as DynamicAuthor?,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,articleTitle: null == articleTitle ? _self.articleTitle : articleTitle // ignore: cast_nullable_to_non_nullable
as String,topic: null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,images: null == images ? _self._images : images // ignore: cast_nullable_to_non_nullable
as List<DynamicImage>,video: freezed == video ? _self.video : video // ignore: cast_nullable_to_non_nullable
as DynamicVideoAttachment?,live: freezed == live ? _self.live : live // ignore: cast_nullable_to_non_nullable
as DynamicLiveAttachment?,originalAuthor: freezed == originalAuthor ? _self.originalAuthor : originalAuthor // ignore: cast_nullable_to_non_nullable
as DynamicAuthor?,originalDescription: null == originalDescription ? _self.originalDescription : originalDescription // ignore: cast_nullable_to_non_nullable
as String,originalItem: freezed == originalItem ? _self.originalItem : originalItem // ignore: cast_nullable_to_non_nullable
as DynamicFeedItem?,commentIdStr: null == commentIdStr ? _self.commentIdStr : commentIdStr // ignore: cast_nullable_to_non_nullable
as String,commentType: null == commentType ? _self.commentType : commentType // ignore: cast_nullable_to_non_nullable
as int,commentCount: null == commentCount ? _self.commentCount : commentCount // ignore: cast_nullable_to_non_nullable
as int,forwardCount: null == forwardCount ? _self.forwardCount : forwardCount // ignore: cast_nullable_to_non_nullable
as int,likeCount: null == likeCount ? _self.likeCount : likeCount // ignore: cast_nullable_to_non_nullable
as int,publishedAt: null == publishedAt ? _self.publishedAt : publishedAt // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicAuthorCopyWith<$Res>? get author {
    if (_self.author == null) {
    return null;
  }

  return $DynamicAuthorCopyWith<$Res>(_self.author!, (value) {
    return _then(_self.copyWith(author: value));
  });
}/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicVideoAttachmentCopyWith<$Res>? get video {
    if (_self.video == null) {
    return null;
  }

  return $DynamicVideoAttachmentCopyWith<$Res>(_self.video!, (value) {
    return _then(_self.copyWith(video: value));
  });
}/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicLiveAttachmentCopyWith<$Res>? get live {
    if (_self.live == null) {
    return null;
  }

  return $DynamicLiveAttachmentCopyWith<$Res>(_self.live!, (value) {
    return _then(_self.copyWith(live: value));
  });
}/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicAuthorCopyWith<$Res>? get originalAuthor {
    if (_self.originalAuthor == null) {
    return null;
  }

  return $DynamicAuthorCopyWith<$Res>(_self.originalAuthor!, (value) {
    return _then(_self.copyWith(originalAuthor: value));
  });
}/// Create a copy of DynamicFeedItem
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DynamicFeedItemCopyWith<$Res>? get originalItem {
    if (_self.originalItem == null) {
    return null;
  }

  return $DynamicFeedItemCopyWith<$Res>(_self.originalItem!, (value) {
    return _then(_self.copyWith(originalItem: value));
  });
}
}

/// @nodoc
mixin _$DynamicFeedPage implements DiagnosticableTreeMixin {

 List<DynamicFeedItem> get items; String get offset; bool get hasMore;
/// Create a copy of DynamicFeedPage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DynamicFeedPageCopyWith<DynamicFeedPage> get copyWith => _$DynamicFeedPageCopyWithImpl<DynamicFeedPage>(this as DynamicFeedPage, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as DynamicFeedPage;
  properties
    ..add(DiagnosticsProperty('type', 'DynamicFeedPage'))
    ..add(DiagnosticsProperty('items', _this.items))..add(DiagnosticsProperty('offset', _this.offset))..add(DiagnosticsProperty('hasMore', _this.hasMore));
}

@override
bool operator ==(Object other) {
  final _this = this as DynamicFeedPage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DynamicFeedPage&&const DeepCollectionEquality().equals(other.items, _this.items)&&(identical(other.offset, _this.offset) || other.offset == _this.offset)&&(identical(other.hasMore, _this.hasMore) || other.hasMore == _this.hasMore));
}


@override
int get hashCode {
  final _this = this as DynamicFeedPage;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.items),_this.offset,_this.hasMore);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as DynamicFeedPage;
  return 'DynamicFeedPage(items: ${_this.items}, offset: ${_this.offset}, hasMore: ${_this.hasMore})';
}


}

/// @nodoc
abstract mixin class $DynamicFeedPageCopyWith<$Res>  {
  factory $DynamicFeedPageCopyWith(DynamicFeedPage value, $Res Function(DynamicFeedPage) _then) = _$DynamicFeedPageCopyWithImpl;
@useResult
$Res call({
 List<DynamicFeedItem> items, String offset, bool hasMore
});




}
/// @nodoc
class _$DynamicFeedPageCopyWithImpl<$Res>
    implements $DynamicFeedPageCopyWith<$Res> {
  _$DynamicFeedPageCopyWithImpl(this._self, this._then);

  final DynamicFeedPage _self;
  final $Res Function(DynamicFeedPage) _then;

/// Create a copy of DynamicFeedPage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? offset = null,Object? hasMore = null,}) {
  return _then(DynamicFeedPage(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<DynamicFeedItem>,offset: null == offset ? _self.offset : offset // ignore: cast_nullable_to_non_nullable
as String,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [DynamicFeedPage].
extension DynamicFeedPagePatterns on DynamicFeedPage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DynamicFeedPage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DynamicFeedPage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DynamicFeedPage value)  $default,){
final _that = this;
switch (_that) {
case _DynamicFeedPage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DynamicFeedPage value)?  $default,){
final _that = this;
switch (_that) {
case _DynamicFeedPage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<DynamicFeedItem> items,  String offset,  bool hasMore)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DynamicFeedPage() when $default != null:
return $default(_that.items,_that.offset,_that.hasMore);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<DynamicFeedItem> items,  String offset,  bool hasMore)  $default,) {final _that = this;
switch (_that) {
case _DynamicFeedPage():
return $default(_that.items,_that.offset,_that.hasMore);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<DynamicFeedItem> items,  String offset,  bool hasMore)?  $default,) {final _that = this;
switch (_that) {
case _DynamicFeedPage() when $default != null:
return $default(_that.items,_that.offset,_that.hasMore);case _:
  return null;

}
}

}

/// @nodoc


class _DynamicFeedPage with DiagnosticableTreeMixin implements DynamicFeedPage {
  const _DynamicFeedPage({ List<DynamicFeedItem> items = const <DynamicFeedItem>[], this.offset = '', this.hasMore = false}): _items = items;
  

 final  List<DynamicFeedItem> _items;
@override@JsonKey() List<DynamicFeedItem> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override@JsonKey() final  String offset;
@override@JsonKey() final  bool hasMore;

/// Create a copy of DynamicFeedPage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DynamicFeedPageCopyWith<_DynamicFeedPage> get copyWith => __$DynamicFeedPageCopyWithImpl<_DynamicFeedPage>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'DynamicFeedPage'))
    ..add(DiagnosticsProperty('items', items))..add(DiagnosticsProperty('offset', offset))..add(DiagnosticsProperty('hasMore', hasMore));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DynamicFeedPage&&const DeepCollectionEquality().equals(other.items, _items)&&(identical(other.offset, offset) || other.offset == offset)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),offset,hasMore);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'DynamicFeedPage(items: $items, offset: $offset, hasMore: $hasMore)';
}


}

/// @nodoc
abstract mixin class _$DynamicFeedPageCopyWith<$Res> implements $DynamicFeedPageCopyWith<$Res> {
  factory _$DynamicFeedPageCopyWith(_DynamicFeedPage value, $Res Function(_DynamicFeedPage) _then) = __$DynamicFeedPageCopyWithImpl;
@override @useResult
$Res call({
 List<DynamicFeedItem> items, String offset, bool hasMore
});




}
/// @nodoc
class __$DynamicFeedPageCopyWithImpl<$Res>
    implements _$DynamicFeedPageCopyWith<$Res> {
  __$DynamicFeedPageCopyWithImpl(this._self, this._then);

  final _DynamicFeedPage _self;
  final $Res Function(_DynamicFeedPage) _then;

/// Create a copy of DynamicFeedPage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? offset = null,Object? hasMore = null,}) {
  return _then(_DynamicFeedPage(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<DynamicFeedItem>,offset: null == offset ? _self.offset : offset // ignore: cast_nullable_to_non_nullable
as String,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
