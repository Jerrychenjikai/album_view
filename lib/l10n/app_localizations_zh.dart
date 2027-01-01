// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => '光桌';

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get choose => '选择';

  @override
  String get back => '返回';

  @override
  String get export => '导出';

  @override
  String get today => '今天';

  @override
  String get unknown => '未知';

  @override
  String get todayTooltip => '回到今天';

  @override
  String get sourceLabel => '来源';

  @override
  String get chooseFolderTooltip => '选择文件夹';

  @override
  String get photoFolderTooltip => '照片文件夹';

  @override
  String get updateLabel => '更新';

  @override
  String get updateTooltip => '重新扫描文件夹，并更新已保存的列表';

  @override
  String get reloadLabel => '读取';

  @override
  String get reloadTooltip => '重新读取';

  @override
  String get shareLabel => '分享';

  @override
  String get shareTooltip => '分享';

  @override
  String get tapBatchToShare => '点击一个batch来分享';

  @override
  String get shareLimitExceeded => '这一摞超过 100 张。请放大时间轴之后再点选。';

  @override
  String get shareNoPhotos => '这一摞里没有可以分享的照片。';

  @override
  String get cannotOpenPhoto => '无法打开这张照片';

  @override
  String get cannotOpenFolderPicker => '没法打开文件夹窗口';

  @override
  String get folderDialogTitle => '照片文件夹';

  @override
  String get folderDialogBody => '填写照片所在的文件夹。留空则改回程序旁边的文件夹。会连同子文件夹里的照片和视频一起读。';

  @override
  String get rangeAll => '全部';

  @override
  String get rangeDays7 => '近 7 天';

  @override
  String get rangeDays30 => '近 30 天';

  @override
  String get rangeThisYear => '今年';

  @override
  String get kindPhotos => '照片';

  @override
  String get kindVideos => '视频';

  @override
  String get importAllYears => '导入全部';

  @override
  String importRecentYears(int years) {
    return '最近 $years 年';
  }

  @override
  String get importYearsTooltip => '相册很大时，只导入最近几年会快很多';

  @override
  String get allYearsOption => '全部';

  @override
  String recentYearsOption(int years) {
    return '最近 $years 年';
  }

  @override
  String get byHour => '按时';

  @override
  String byHours(int count) {
    return '按$count时';
  }

  @override
  String get byDay => '按日';

  @override
  String byDays(int count) {
    return '按$count日';
  }

  @override
  String get byWeek => '按周';

  @override
  String byWeeks(int count) {
    return '按$count周';
  }

  @override
  String get byMonth => '按月';

  @override
  String byMonths(int count) {
    return '按$count月';
  }

  @override
  String get byYear => '按年';

  @override
  String byYears(int count) {
    return '按$count年';
  }

  @override
  String get locateInAlbum => '在相册中显示';

  @override
  String get locateInFolder => '在文件夹中显示';

  @override
  String get previewHintGrid => '点一张看原图    长按或右键翻面    点空白或 Esc 返回';

  @override
  String get previewHintGridMobile => '点一张看原图    长按翻面    点空白或下滑返回';

  @override
  String get previewHintZoom => '拖动移动    双指或滚轮缩放    点周围返回';

  @override
  String get previewHintZoomMobile => '左右滑动切换    双指缩放和移动    点空白或下滑返回';

  @override
  String get previewHintZoomMac => '方向键切换    触控板双指缩放和移动    点击任意处或 Esc 返回';

  @override
  String get previewHintZoomPc => '方向键切换    滚轮缩放    右键按住拖动    点击任意处或 Esc 返回';

  @override
  String get previewHintVideoMobile =>
      '轻点播放/暂停    左右滑动切换    双指缩放和移动    点空白或下滑返回';

  @override
  String get previewHintLivePhotoMobile =>
      '轻点播放实况    左右滑动切换    双指缩放和移动    点空白或下滑返回';

  @override
  String get previewHintVideoMac =>
      '空格播放/暂停    方向键切换    触控板双指缩放和移动    点击任意处或 Esc 返回';

  @override
  String get previewHintVideoPc =>
      '空格播放/暂停    方向键切换    滚轮缩放    右键按住拖动    点击任意处或 Esc 返回';

  @override
  String get livePhotoBadge => '实况';

  @override
  String get videoBadge => '视频';

  @override
  String videoDuration(String duration) {
    return '视频  $duration';
  }

  @override
  String get noLocation => '没有位置';

  @override
  String get unknownCameraBody => '未知机身';

  @override
  String get unknownLens => '未知镜头';

  @override
  String get noExposureInfo => '无曝光信息';

  @override
  String get shareCardError => '这张分享图没有铺好';

  @override
  String get shareMaxThree => '最多三张';

  @override
  String get shareFileName => '光桌.jpg';

  @override
  String get shareSystemFailed => '系统没有打开分享';

  @override
  String get shareHint => '点下面的照片，最多三张 · 左右滑动换风格';

  @override
  String get shareTemplatesTitle => '分享模板';

  @override
  String get shareGalleryHint => '点下面的照片，最多三张 · 点模板进入预览';

  @override
  String get shareCategoryPolaroid => '拍立得与桌面';

  @override
  String get shareCategoryGallery => '画廊与相框';

  @override
  String get shareCategoryEditorial => '胶片与排版';

  @override
  String get shareCategoryCustom => '自定义';

  @override
  String get shareAddTemplate => '新建模板';

  @override
  String get shareDelete => '删除';

  @override
  String get shareCustomHint => '最多选 4 张：第 1 张为背景，后 3 张放在背景上';

  @override
  String get shareCustomSaved => '模板已保存';

  @override
  String get shareCustomNeedBackground => '请先选择至少 1 张照片作为背景';

  @override
  String get shareMaxFour => '最多四张（1 张背景 + 3 张照片）';

  @override
  String get shareBgBadge => '背';

  @override
  String get shareBorderStyle => '边框';

  @override
  String get shareBorderPolaroid => '拍立得边框';

  @override
  String get shareBorderThin => '细边框';

  @override
  String get shareBorderNone => '无边框';

  @override
  String get shareBorderColor => '边框颜色';

  @override
  String get shareThemeColors => '背景主题色';

  @override
  String get sharePolaroidBorder => '拍立得边框';

  @override
  String get shareBlurBackground => '背景高斯模糊';

  @override
  String get shareLayoutArrangement => '照片排列';

  @override
  String get shareLayoutLandscapeOverlap => '三张重叠';

  @override
  String get shareLayoutLandscapeRow => '三张并排';

  @override
  String get shareLayoutPortraitStagger => '三张错落';

  @override
  String get shareLayoutPortraitColumn => '三张并列';

  @override
  String shareCustomTemplateName(int index) {
    return '自定义 $index';
  }

  @override
  String get shareComposing => '正在排版…';

  @override
  String get shareStyleDesk => '木桌';

  @override
  String get shareStyleBoard => '公告板';

  @override
  String get shareStyleGallery => '画廊';

  @override
  String get shareStyleAlbum => '相簿';

  @override
  String get shareStyleFrames => '相框';

  @override
  String get shareStyleFilm => '胶片';

  @override
  String get shareStylePolaroid => '拍立得';

  @override
  String get shareStyleNewspaper => '报纸';

  @override
  String get shareStyleCollage => '拼图';

  @override
  String get shareWatermark => '光桌｜LightTable';

  @override
  String get shareSettings => '设置';

  @override
  String get shareSettingsFont => '字体';

  @override
  String get shareFontDefault => '默认';

  @override
  String get shareFontYrdzst => '杨任东竹石体';

  @override
  String get shareFontZcoolKuaile => 'ZCOOL KuaiLe';

  @override
  String get shareFontZhiMangXing => 'Zhi Mang Xing';

  @override
  String get shareSettingsLanguage => '语言';

  @override
  String get shareLanguageZh => '中文';

  @override
  String get shareLanguageEn => 'English';

  @override
  String get shareSettingsDateFormat => '日期格式';

  @override
  String get shareDateSeparator => '分隔符';

  @override
  String get shareDateOrder => '顺序';

  @override
  String get shareDateOrderMdy => '月 / 日 / 年';

  @override
  String get shareDateOrderDmy => '日 / 月 / 年';

  @override
  String get shareDateOrderYmd => '年 / 月 / 日';

  @override
  String get shareDateShowYear => '显示年份';

  @override
  String get shareShowCity => '显示城市';

  @override
  String get shareShowHolidayStickers => '显示节日贴纸';

  @override
  String get shareAsLivePhoto => '分享为实况照片';

  @override
  String shareLivePhotoItem(int index) {
    return '照片 $index';
  }

  @override
  String get shareLiveIncludeMotion => '加入实况';

  @override
  String get shareLiveIncludeAudio => '加入声音';

  @override
  String get emptySystemAlbum => '相册里没有照片。\n如果刚允许了权限，点「读取」再试一次。';

  @override
  String get emptyMacNoFolder => '还没有选照片文件夹。\n点「来源」，在系统弹窗里选一个文件夹。';

  @override
  String get emptyNoPhotos => '没有照片。点「读取」再试一次。';

  @override
  String emptyFolderPlace(String place) {
    return '没有在这里找到照片：\n$place\n系统「照片」图库不会被拆开。可以点「来源」换一个文件夹，再点「读取」。';
  }

  @override
  String get scanCountingStart => '正在清点文件夹';

  @override
  String scanCountingFiles(int count) {
    return '正在清点 · 已看到 $count 个文件';
  }

  @override
  String get scanLoadingStart => '正在读取';

  @override
  String scanLoadingFound(int count) {
    return '正在读取 · 已找到 $count';
  }

  @override
  String scanLoadingProgress(int done, int total) {
    return '正在读取 $done/$total · 读完后可以点开';
  }

  @override
  String get systemAlbum => '系统相册';

  @override
  String get defaultSourceSuffix => '（默认）';

  @override
  String errFolderNotFound(String path) {
    return '找不到文件夹：$path\n点「来源」写一个照片文件夹，或把照片放进这个目录。';
  }

  @override
  String get errMacReselectHint => ' 请点「来源」，在系统弹窗里重新选一次。';

  @override
  String errCannotReadFolder(String path, String detail, String hint) {
    return '无法读取文件夹：$path $detail$hint';
  }

  @override
  String get errFileNotFound => '找不到这个文件';

  @override
  String get errCannotRevealFinder => '无法在访达中显示';

  @override
  String get errCannotOpenFolder => '无法打开所在文件夹';

  @override
  String get errNoBookmarkAuth => '没有拿到可以保存的授权。';

  @override
  String get errMacFolderInvalid => '上次选的文件夹已经失效。请点「来源」再选一次。';

  @override
  String get errMacPickFolder => '请点「来源」，在弹窗里选一个照片文件夹。';

  @override
  String get errMacFolderDenied => '系统没有继续允许读取上次选的文件夹。请点「来源」再选一次。';

  @override
  String get errNoAlbumPermission => '没有相册访问权限。请在系统设置中允许读取照片和视频，然后点「读取」。';

  @override
  String get errPhotoNotFoundInAlbum => '相册里找不到这张照片';

  @override
  String get errCannotOpenAlbum => '打不开相册';
}
