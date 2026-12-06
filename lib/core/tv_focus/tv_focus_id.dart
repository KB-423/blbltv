/// 全应用命名焦点与命名区域标识（对标 Compose for TV `FocusRequester` 命名锚点）。
enum TvFocusId {
  // 顶栏与主分类导航域
  topSearch('top.search'),
  topHistory('top.history'),
  topAvatar('top.avatar'),
  navLive('nav.live'),
  navRecommend('nav.recommend'),
  navPopular('nav.popular'),
  navChannel('nav.channel'),
  navDynamics('nav.dynamics'),
  navBangumi('nav.bangumi'),
  navCinema('nav.cinema'),

  // 各业务内容区域（对应 TvFocusGroup 区域记忆体）
  regionHomeRail('region.home.rail'),
  regionPopularRail('region.popular.rail'),
  regionChannelMain('region.channel.main'),
  regionChannelSub('region.channel.sub'),
  regionChannelGrid('region.channel.grid'),
  regionDynamicsFeed('region.dynamics.feed'),
  regionLiveGrid('region.live.grid'),
  regionBangumiGrid('region.bangumi.grid'),
  regionCinemaShelf('region.cinema.shelf'),
  regionSearchGrid('region.search.grid'),
  regionUserSection('region.user.section'),

  // 播放器与浮层域
  playerCanvas('player.canvas'),
  playerRecommendPure('player.recommend.pure'),
  playerControls('player.controls'),
  playerControlsProgress('player.controls.progress'),
  playerControlsPlayPause('player.controls.playPause'),
  playerControlsQualityBtn('player.controls.qualityBtn'),
  playerControlsEpisodeBtn('player.controls.episodeBtn'),
  playerQualityPanel('player.quality.panel'),
  playerEpisodeDrawer('player.episode.drawer');

  final String key;
  const TvFocusId(this.key);

  /// 是否属于顶部功能栏或主分类导航域
  bool get isTopNav => key.startsWith('top.') || key.startsWith('nav.');
}
