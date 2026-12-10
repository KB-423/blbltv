import 'package:material_ui/material_ui.dart';

import '../core/tv_focus/tv_focus.dart';
import '../core/tv_ui/tv_ui.dart';

/// TV 分区上下翻页容器组件 (Section Paging View)
///
/// 核心规范 (SPEC-004 Req 7):
/// 1. 内部容纳多个由独立 [TvFocusGroup] 构成的组件列表 [sections]；
/// 2. 默认展示第 0 项 ([sections.elementAt(0)])；
/// 3. 当焦点达到第 0 项的底部边界且用户再次按向下键时，触发平滑上移动画切换至 [sections.elementAt(1)]；
/// 4. 反之，在第 1 项顶部边界按向上键时，触发平滑下移动画返回 [sections.elementAt(0)]；
/// 5. 各自保持独立的区域边界保护与焦点记忆。
class TvSectionPagingView extends StatefulWidget {
  final List<Widget> sections;
  final Duration duration;
  final Curve curve;
  final ValueChanged<int>? onSectionChanged;

  const TvSectionPagingView({
    super.key,
    required this.sections,
    this.duration = const Duration(milliseconds: 320),
    this.curve = Curves.easeOutCubic,
    this.onSectionChanged,
  }) : assert(sections.length > 0, 'sections must not be empty');

  @override
  State<TvSectionPagingView> createState() => TvSectionPagingViewState();
}

class TvSectionPagingViewState extends State<TvSectionPagingView> {
  int _currentIndex = 0;

  int get currentIndex => _currentIndex;

  void nextSection() {
    if (_currentIndex < widget.sections.length - 1) {
      setState(() {
        _currentIndex++;
      });
      widget.onSectionChanged?.call(_currentIndex);
    }
  }

  void previousSection() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
      });
      widget.onSectionChanged?.call(_currentIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentSection = widget.sections[_currentIndex];

    return TvCrossfade(
      duration: widget.duration,
      child: KeyedSubtree(
        key: ValueKey<int>(_currentIndex),
        child: TvFocusGroup(
          memoryKey: 'section_paging_$_currentIndex',
          enter: TvEnterBehavior.restore,
          verticalEdge: TvEdgeBehavior.stop,
          horizontalEdge: TvEdgeBehavior.stop,
          onEdge: (direction) {
            if (direction == TraversalDirection.down) {
              nextSection();
            } else if (direction == TraversalDirection.up) {
              previousSection();
            }
          },
          child: currentSection,
        ),
      ),
    );
  }
}
