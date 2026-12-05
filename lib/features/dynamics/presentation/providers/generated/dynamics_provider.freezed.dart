// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of '../dynamics_provider.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DynamicsFeedState {

 List<DynamicFeedItem> get items; String get offset; bool get hasMore; bool get isLoadingMore; String? get loadMoreError;
/// Create a copy of DynamicsFeedState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DynamicsFeedStateCopyWith<DynamicsFeedState> get copyWith => _$DynamicsFeedStateCopyWithImpl<DynamicsFeedState>(this as DynamicsFeedState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DynamicsFeedState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DynamicsFeedState&&const DeepCollectionEquality().equals(other.items, _this.items)&&(identical(other.offset, _this.offset) || other.offset == _this.offset)&&(identical(other.hasMore, _this.hasMore) || other.hasMore == _this.hasMore)&&(identical(other.isLoadingMore, _this.isLoadingMore) || other.isLoadingMore == _this.isLoadingMore)&&(identical(other.loadMoreError, _this.loadMoreError) || other.loadMoreError == _this.loadMoreError));
}


@override
int get hashCode {
  final _this = this as DynamicsFeedState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.items),_this.offset,_this.hasMore,_this.isLoadingMore,_this.loadMoreError);
}

@override
String toString() {
  final _this = this as DynamicsFeedState;
  return 'DynamicsFeedState(items: ${_this.items}, offset: ${_this.offset}, hasMore: ${_this.hasMore}, isLoadingMore: ${_this.isLoadingMore}, loadMoreError: ${_this.loadMoreError})';
}


}

/// @nodoc
abstract mixin class $DynamicsFeedStateCopyWith<$Res>  {
  factory $DynamicsFeedStateCopyWith(DynamicsFeedState value, $Res Function(DynamicsFeedState) _then) = _$DynamicsFeedStateCopyWithImpl;
@useResult
$Res call({
 List<DynamicFeedItem> items, String offset, bool hasMore, bool isLoadingMore, String? loadMoreError
});




}
/// @nodoc
class _$DynamicsFeedStateCopyWithImpl<$Res>
    implements $DynamicsFeedStateCopyWith<$Res> {
  _$DynamicsFeedStateCopyWithImpl(this._self, this._then);

  final DynamicsFeedState _self;
  final $Res Function(DynamicsFeedState) _then;

/// Create a copy of DynamicsFeedState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? offset = null,Object? hasMore = null,Object? isLoadingMore = null,Object? loadMoreError = freezed,}) {
  return _then(DynamicsFeedState(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<DynamicFeedItem>,offset: null == offset ? _self.offset : offset // ignore: cast_nullable_to_non_nullable
as String,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,isLoadingMore: null == isLoadingMore ? _self.isLoadingMore : isLoadingMore // ignore: cast_nullable_to_non_nullable
as bool,loadMoreError: freezed == loadMoreError ? _self.loadMoreError : loadMoreError // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [DynamicsFeedState].
extension DynamicsFeedStatePatterns on DynamicsFeedState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DynamicsFeedState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DynamicsFeedState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DynamicsFeedState value)  $default,){
final _that = this;
switch (_that) {
case _DynamicsFeedState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DynamicsFeedState value)?  $default,){
final _that = this;
switch (_that) {
case _DynamicsFeedState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<DynamicFeedItem> items,  String offset,  bool hasMore,  bool isLoadingMore,  String? loadMoreError)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DynamicsFeedState() when $default != null:
return $default(_that.items,_that.offset,_that.hasMore,_that.isLoadingMore,_that.loadMoreError);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<DynamicFeedItem> items,  String offset,  bool hasMore,  bool isLoadingMore,  String? loadMoreError)  $default,) {final _that = this;
switch (_that) {
case _DynamicsFeedState():
return $default(_that.items,_that.offset,_that.hasMore,_that.isLoadingMore,_that.loadMoreError);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<DynamicFeedItem> items,  String offset,  bool hasMore,  bool isLoadingMore,  String? loadMoreError)?  $default,) {final _that = this;
switch (_that) {
case _DynamicsFeedState() when $default != null:
return $default(_that.items,_that.offset,_that.hasMore,_that.isLoadingMore,_that.loadMoreError);case _:
  return null;

}
}

}

/// @nodoc


class _DynamicsFeedState implements DynamicsFeedState {
  const _DynamicsFeedState({ List<DynamicFeedItem> items = const <DynamicFeedItem>[], this.offset = '', this.hasMore = true, this.isLoadingMore = false, this.loadMoreError}): _items = items;
  

 final  List<DynamicFeedItem> _items;
@override@JsonKey() List<DynamicFeedItem> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override@JsonKey() final  String offset;
@override@JsonKey() final  bool hasMore;
@override@JsonKey() final  bool isLoadingMore;
@override final  String? loadMoreError;

/// Create a copy of DynamicsFeedState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DynamicsFeedStateCopyWith<_DynamicsFeedState> get copyWith => __$DynamicsFeedStateCopyWithImpl<_DynamicsFeedState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DynamicsFeedState&&const DeepCollectionEquality().equals(other.items, _items)&&(identical(other.offset, offset) || other.offset == offset)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore)&&(identical(other.isLoadingMore, isLoadingMore) || other.isLoadingMore == isLoadingMore)&&(identical(other.loadMoreError, loadMoreError) || other.loadMoreError == loadMoreError));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),offset,hasMore,isLoadingMore,loadMoreError);
}

@override
String toString() {
    return 'DynamicsFeedState(items: $items, offset: $offset, hasMore: $hasMore, isLoadingMore: $isLoadingMore, loadMoreError: $loadMoreError)';
}


}

/// @nodoc
abstract mixin class _$DynamicsFeedStateCopyWith<$Res> implements $DynamicsFeedStateCopyWith<$Res> {
  factory _$DynamicsFeedStateCopyWith(_DynamicsFeedState value, $Res Function(_DynamicsFeedState) _then) = __$DynamicsFeedStateCopyWithImpl;
@override @useResult
$Res call({
 List<DynamicFeedItem> items, String offset, bool hasMore, bool isLoadingMore, String? loadMoreError
});




}
/// @nodoc
class __$DynamicsFeedStateCopyWithImpl<$Res>
    implements _$DynamicsFeedStateCopyWith<$Res> {
  __$DynamicsFeedStateCopyWithImpl(this._self, this._then);

  final _DynamicsFeedState _self;
  final $Res Function(_DynamicsFeedState) _then;

/// Create a copy of DynamicsFeedState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? offset = null,Object? hasMore = null,Object? isLoadingMore = null,Object? loadMoreError = freezed,}) {
  return _then(_DynamicsFeedState(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<DynamicFeedItem>,offset: null == offset ? _self.offset : offset // ignore: cast_nullable_to_non_nullable
as String,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,isLoadingMore: null == isLoadingMore ? _self.isLoadingMore : isLoadingMore // ignore: cast_nullable_to_non_nullable
as bool,loadMoreError: freezed == loadMoreError ? _self.loadMoreError : loadMoreError // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
