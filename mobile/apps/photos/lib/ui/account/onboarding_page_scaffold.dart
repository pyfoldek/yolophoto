import "dart:async";
import "dart:math" as math;

import "package:ente_components/ente_components.dart";
import "package:ente_components/hugeicons.dart";
import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:photos/ui/settings/developer_settings_tap_area.dart";
import "package:photos/yolo/ui/yolo_hero.dart";

enum OnboardingIllustration {
  login(0.535, -30.8, 3.9),
  email(0.533, -25.8, 13.5),
  password(0.5289, -36.2, -2.1),
  forgotPassword(0.5294, -28.5, -6.1),
  key(0.5325, -31, 6.7),
  recoveryKey(0.4714, -29.4, -4.6),
  pricing(0.535, -20.8, 7.9),
  permission(1, 69, 0, artboardWidth: 375, artboardHeight: 315);

  const OnboardingIllustration(
    this.scale,
    this.topOffset,
    this.centerOffset, {
    this.artboardWidth = 500,
    this.artboardHeight = 509,
  });

  final double scale;
  final double topOffset;
  final double centerOffset;
  final double artboardWidth;
  final double artboardHeight;

  double get width => artboardWidth * scale;
  double get height => artboardHeight * scale;
}

enum OnboardingTitleBarStyle { card, header }

class OnboardingPageScaffold extends StatefulWidget {
  const OnboardingPageScaffold({
    super.key,
    required this.title,
    required this.illustration,
    required this.body,
    this.actions = const [],
    this.headerHeight = defaultHeaderHeight,
    this.fitsHeaderToContent = false,
    this.illustrationScale = 1,
    this.minimumKeyboardHeaderHeight = 0,
    this.showBackButton = true,
    this.titleStyle,
    this.titleMaxWidth,
    this.titleMaxLines = 2,
    this.titleBarStyle = OnboardingTitleBarStyle.card,
    this.headerTrailing,
    this.titleTopPadding,
    this.isBodyCentered = false,
    this.pinActions = false,
    this.showDeveloperSettingsTapArea = false,
    this.bodyHorizontalPadding = horizontalPadding,
    this.manageInputFocus = true,
  });

  static const double defaultHeaderHeight = 159;
  static const double compactHeaderHeight = 82;
  static const double planHeaderHeight = 148;
  static const double horizontalPadding = Spacing.xxl;

  final String title;
  final OnboardingIllustration illustration;
  final Widget body;
  final List<Widget> actions;
  final double headerHeight;
  final bool fitsHeaderToContent;
  final double illustrationScale;
  final double minimumKeyboardHeaderHeight;
  final bool showBackButton;
  final TextStyle? titleStyle;
  final double? titleMaxWidth;
  final int? titleMaxLines;
  final OnboardingTitleBarStyle titleBarStyle;
  final Widget? headerTrailing;
  final double? titleTopPadding;
  final bool isBodyCentered;

  // Only pin actions on pages that never show the keyboard.
  final bool pinActions;
  final bool showDeveloperSettingsTapArea;
  final double bodyHorizontalPadding;
  final bool manageInputFocus;

  @override
  State<OnboardingPageScaffold> createState() => OnboardingPageScaffoldState();
}

class OnboardingPageScaffoldState extends State<OnboardingPageScaffold> {
  static const double _cardRadius = Radii.bottomSheet;
  static const double _cardBorderWidth = 1;
  static const double _titleBarHeight = 48;
  static const double _titleBarTopInset = 33;
  static const double _titleBarBottomInset = 17;
  static const double _inlineTitleTopInset = 36;
  static const double _inlineTitleBottomInset = 20;
  static const double _headerBarCenter = 33;
  static const double _headerBarLeftInset = 10;
  static const double _headerBarRightInset = 11;
  static const double _minimumVisibleHeaderHeight = 48;
  static const double _footerSpacing = Spacing.lg;
  static const double _footerInset = Spacing.xxl;

  ModalRoute<dynamic>? _route;
  ValueNotifier<bool>? _userGestureInProgress;
  final _titleKey = GlobalKey();
  final _bodyKey = GlobalKey();
  final _footerKey = GlobalKey();
  final _scrollKey = GlobalKey();
  EdgeInsets _viewInsets = EdgeInsets.zero;
  double? _contentHeight;
  double _measuredTitleHeight = _titleBarHeight;
  double _measuredFooterHeight = 0;
  double _footerSafeArea = 0;
  bool _measurementScheduled = false;

  double get _illustrationRevealHeight =>
      (widget.illustration.topOffset + widget.illustration.height / 2) *
      widget.illustrationScale;

  bool get _isTransitioning =>
      (_route?.animation?.isAnimating ?? false) ||
      (_route?.secondaryAnimation?.isAnimating ?? false) ||
      (_userGestureInProgress?.value ?? false);

  double get _titleTopInset =>
      widget.titleTopPadding ??
      (widget.titleBarStyle == OnboardingTitleBarStyle.card
          ? _titleBarTopInset
          : _inlineTitleTopInset);

  double get _keyboardProgress =>
      (_viewInsets.bottom / OnboardingPageScaffold.defaultHeaderHeight).clamp(
        0.0,
        1.0,
      );

  double get _titleBottomInset {
    final inset = widget.titleBarStyle == OnboardingTitleBarStyle.card
        ? _titleBarBottomInset
        : _inlineTitleBottomInset;
    return inset + (Spacing.sm - inset) * _keyboardProgress;
  }

  // Wait for entry to finish; interrupting it can freeze the pose.
  /// Pages announce moments here; the still picture has nothing to play.
  void trigger(String name) {}

  @override
  void initState() {
    super.initState();
    _scheduleContentMeasurement();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _route) {
      _route?.animation?.removeStatusListener(_onRouteAnimationStatus);
      _route?.secondaryAnimation?.removeStatusListener(
        _onSecondaryAnimationStatus,
      );
      _userGestureInProgress?.removeListener(_onUserGestureChanged);
      _route = route;
      _userGestureInProgress = route?.navigator?.userGestureInProgressNotifier;
      _userGestureInProgress?.addListener(_onUserGestureChanged);
      route?.animation?.addStatusListener(_onRouteAnimationStatus);
      route?.secondaryAnimation?.addStatusListener(_onSecondaryAnimationStatus);
    }
  }

  @override
  void dispose() {
    _route?.animation?.removeStatusListener(_onRouteAnimationStatus);
    _route?.secondaryAnimation?.removeStatusListener(
      _onSecondaryAnimationStatus,
    );
    _userGestureInProgress?.removeListener(_onUserGestureChanged);
    super.dispose();
  }

  void _onRouteAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      setState(() {});
      _revealFocusedInput();
    }
  }

  void _onSecondaryAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed ||
        status == AnimationStatus.completed) {
      setState(() {});
      _revealFocusedInput();
    }
  }

  void _onUserGestureChanged() {
    if (!(_userGestureInProgress?.value ?? false)) {
      setState(() {});
      _revealFocusedInput();
    }
  }

  void _revealFocusedInput() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(_route?.isCurrent ?? true) || _isTransitioning) {
        return;
      }
      final focusContext = FocusManager.instance.primaryFocus?.context;
      if (focusContext == null || !focusContext.mounted) return;
      if (focusContext.findAncestorStateOfType<OnboardingPageScaffoldState>() !=
          this) {
        return;
      }
      final input = focusContext.findAncestorStateOfType<EditableTextState>();
      if (input == null || !input.textEditingValue.selection.isValid) return;
      if (input.widget.maxLines == 1) {
        unawaited(
          Scrollable.ensureVisible(
            focusContext,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ),
        );
      } else {
        input.bringIntoView(input.textEditingValue.selection.extent);
      }
    });
  }

  void _onHeaderAnimationEnd() {
    if (_viewInsets.bottom > 0) _revealFocusedInput();
  }

  void _scheduleContentMeasurement() {
    if (_measurementScheduled) return;
    _measurementScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measurementScheduled = false;
      if (!mounted) return;
      final titleSize = _titleKey.currentContext?.size;
      final bodySize = _bodyKey.currentContext?.size;
      if (titleSize == null || bodySize == null) return;
      final footerSize = _footerKey.currentContext?.size;
      final contentHeight =
          _cardBorderWidth * 2 +
          titleSize.height +
          bodySize.height +
          (footerSize == null
              ? 0
              : footerSize.height - _footerSafeArea - _footerInset * 2);
      final footerHeight = footerSize?.height ?? 0;
      if (_contentHeight != null &&
          (_contentHeight! - contentHeight).abs() < precisionErrorTolerance &&
          (_measuredTitleHeight - titleSize.height).abs() <
              precisionErrorTolerance &&
          (_measuredFooterHeight - footerHeight).abs() <
              precisionErrorTolerance) {
        return;
      }
      setState(() {
        _contentHeight = contentHeight;
        _measuredTitleHeight = titleSize.height;
        _measuredFooterHeight = footerHeight;
      });
    });
  }

  Widget _measureContent(GlobalKey key, Widget child) {
    return SizeChangedLayoutNotifier(key: key, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.componentColors;
    final mediaQuery = MediaQuery.of(context);
    final keyboardChanged = _viewInsets != mediaQuery.viewInsets;
    _viewInsets = mediaQuery.viewInsets;
    final isKeyboardOpen = mediaQuery.viewInsets.bottom > 0;

    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _scheduleContentMeasurement();
        return false;
      },
      child: Scaffold(
        backgroundColor: colors.backgroundBase,
        resizeToAvoidBottomInset: true,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final availableHeaderHeight = _contentHeight == null
                ? widget.headerHeight
                : constraints.maxHeight -
                      mediaQuery.padding.top -
                      _contentHeight! -
                      _titleTopInset -
                      _titleBottomInset -
                      (widget.actions.isEmpty
                          ? 0
                          : _footerInset * 2 + mediaQuery.padding.bottom);
            final minimumHeaderHeight =
                widget.titleBarStyle == OnboardingTitleBarStyle.header
                ? math.min(
                    widget.headerHeight,
                    _headerBarCenter + _titleBarHeight / 2,
                  )
                : math.min(
                    widget.minimumKeyboardHeaderHeight,
                    math.max(
                      0,
                      constraints.maxHeight -
                          mediaQuery.padding.top -
                          _measuredFooterHeight -
                          _titleTopInset -
                          _titleBottomInset -
                          _measuredTitleHeight -
                          _titleBarHeight,
                    ),
                  );
            final fittedHeaderHeight = availableHeaderHeight.clamp(
              minimumHeaderHeight,
              widget.headerHeight,
            );
            final keyboardHeaderHeight =
                widget.titleBarStyle == OnboardingTitleBarStyle.card &&
                    fittedHeaderHeight < _minimumVisibleHeaderHeight
                ? 0.0
                : fittedHeaderHeight;
            final headerHeight =
                mediaQuery.padding.top +
                (isKeyboardOpen
                    ? keyboardHeaderHeight
                    : !widget.fitsHeaderToContent
                    ? widget.headerHeight
                    : fittedHeaderHeight >= _illustrationRevealHeight
                    ? fittedHeaderHeight
                    : minimumHeaderHeight);
            return Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: constraints.maxHeight),
                  child: AnimatedContainer(
                    duration:
                        _isTransitioning ||
                            _contentHeight == null ||
                            keyboardChanged ||
                            widget.fitsHeaderToContent ||
                            mediaQuery.disableAnimations
                        ? Duration.zero
                        : Motion.slow,
                    curve: Curves.easeOutCubic,
                    height: headerHeight,
                    onEnd: _onHeaderAnimationEnd,
                    child: _buildHeader(colors, mediaQuery),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => _buildCard(
                      context,
                      colors,
                      mediaQuery,
                      constraints.maxHeight,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(ColorTokens colors, MediaQueryData mediaQuery) {
    final illustration = widget.illustration;
    final compactIllustrationScale = mediaQuery.viewInsets.bottom > 0
        ? switch (illustration) {
            OnboardingIllustration.login ||
            OnboardingIllustration.password => 0.85,
            OnboardingIllustration.email => 0.65,
            OnboardingIllustration.key
                when widget.minimumKeyboardHeaderHeight > 0 =>
              0.65,
            _ => 0.0,
          }
        : 0.0;
    final hasHeaderBar = widget.titleBarStyle == OnboardingTitleBarStyle.header;
    final canPop = widget.showBackButton && (_route?.canPop ?? false);
    return LayoutBuilder(
      builder: (context, constraints) {
        final visibleHeaderHeight =
            constraints.maxHeight - mediaQuery.padding.top;
        final naturalScale = widget.fitsHeaderToContent
            ? 1.0
            : widget.headerHeight > 0
            ? (visibleHeaderHeight / widget.headerHeight).clamp(0.0, 1.0)
            : 0.0;
        final illustrationScale = compactIllustrationScale > 0
            ? math.max(
                naturalScale,
                (visibleHeaderHeight /
                        OnboardingPageScaffold.compactHeaderHeight *
                        compactIllustrationScale)
                    .clamp(0.0, compactIllustrationScale),
              )
            : naturalScale;
        final artScale = illustrationScale * widget.illustrationScale;
        final illustrationTop =
            illustration.topOffset * artScale +
            (compactIllustrationScale > 0
                ? (visibleHeaderHeight - widget.headerHeight) *
                      illustrationScale *
                      0.18
                : 0);
        final isIllustrationVisible =
            illustrationScale > 0 &&
            (!widget.fitsHeaderToContent ||
                visibleHeaderHeight >= _illustrationRevealHeight);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              bottom: -_cardRadius,
              child: ColoredBox(color: colors.green),
            ),
            if (hasHeaderBar)
              Positioned(
                top:
                    mediaQuery.padding.top +
                    _headerBarCenter -
                    _titleBarHeight / 2,
                left: mediaQuery.padding.left + _headerBarLeftInset,
                right: mediaQuery.padding.right + _headerBarRightInset,
                height: _titleBarHeight,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      width: _titleBarHeight,
                      child: canPop
                          ? _backButton(context, colors.specialWhite)
                          : null,
                    ),
                    SizedBox(
                      width: _titleBarHeight,
                      child: widget.headerTrailing,
                    ),
                  ],
                ),
              ),
            Positioned(
              top: mediaQuery.padding.top + illustrationTop,
              left: 0,
              right: 0,
              height: illustration.height,
              child: IgnorePointer(
                child: Visibility(
                  visible: isIllustrationVisible,
                  maintainState: true,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minWidth: 0,
                    maxWidth: double.infinity,
                    minHeight: 0,
                    child: Transform.translate(
                      offset: Offset(illustration.centerOffset * artScale, 0),
                      child: Transform.scale(
                        scale: artScale,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: illustration.width,
                          height: illustration.height,
                          child: const FittedBox(child: YoloHero()),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _backButton(BuildContext context, Color color) {
    return ListenableBuilder(
      listenable: FocusManager.instance,
      builder: (context, child) {
        if (!widget.manageInputFocus) return child!;
        final focusContext = FocusManager.instance.primaryFocus?.context;
        final input = focusContext
            ?.findAncestorStateOfType<EditableTextState>();
        return TextFieldTapRegion(
          key: ValueKey(input?.widget.groupId),
          groupId: input?.widget.groupId ?? EditableText,
          child: child!,
        );
      },
      child: IconButtonComponent(
        variant: IconButtonComponentVariant.unfilled,
        size: _titleBarHeight,
        iconSize: IconSizes.medium,
        icon: HugeIcon(icon: HugeIcons.strokeRoundedArrowLeft02, color: color),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onTap: () => Navigator.of(context).maybePop(),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    ColorTokens colors,
    MediaQueryData mediaQuery,
    double availableHeight,
  ) {
    final hasCardTitleBar =
        widget.titleBarStyle == OnboardingTitleBarStyle.card;
    final canPop =
        hasCardTitleBar && widget.showBackButton && (_route?.canPop ?? false);
    final titleText = Text(
      widget.title,
      textAlign: TextAlign.center,
      maxLines: widget.titleMaxLines,
      overflow: widget.titleMaxLines == null ? null : TextOverflow.ellipsis,
      style: (widget.titleStyle ?? TextStyles.display2).copyWith(
        color: colors.textBase,
      ),
    );
    final titleMaxWidth = widget.titleMaxWidth;
    final title = titleMaxWidth == null
        ? titleText
        : Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: titleMaxWidth),
              child: titleText,
            ),
          );
    final titleContent = widget.showDeveloperSettingsTapArea
        ? DeveloperSettingsTapArea(
            behavior: HitTestBehavior.translucent,
            child: title,
          )
        : title;
    final isKeyboardOpen = mediaQuery.viewInsets.bottom > 0;
    final hasPinnedFooter =
        widget.actions.isNotEmpty && (widget.pinActions || isKeyboardOpen);
    final hasScrollingFooter = widget.actions.isNotEmpty && !hasPinnedFooter;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.backgroundBase,
        border: Border.all(color: colors.strokeDark, width: _cardBorderWidth),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(_cardRadius),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListenableBuilder(
              listenable: FocusManager.instance,
              builder: (context, child) {
                if (!widget.manageInputFocus) return child!;
                final input = FocusManager.instance.primaryFocus?.context
                    ?.findAncestorStateOfType<EditableTextState>();
                return TextFieldTapRegion(
                  key: ValueKey(input?.widget.groupId),
                  groupId: input?.widget.groupId ?? EditableText,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                    child: child!,
                  ),
                );
              },
              child: CustomScrollView(
                key: _scrollKey,
                slivers: [
                  if (hasCardTitleBar)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        mediaQuery.padding.left +
                            OnboardingPageScaffold.horizontalPadding -
                            Spacing.md,
                        _titleTopInset,
                        mediaQuery.padding.right +
                            OnboardingPageScaffold.horizontalPadding -
                            Spacing.md,
                        _titleBottomInset,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _measureContent(
                          _titleKey,
                          Row(
                            children: [
                              SizedBox(
                                width: _titleBarHeight,
                                height: _titleBarHeight,
                                child: canPop
                                    ? _backButton(context, colors.textBase)
                                    : null,
                              ),
                              Expanded(child: titleContent),
                              const SizedBox(width: _titleBarHeight),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        mediaQuery.padding.left +
                            OnboardingPageScaffold.horizontalPadding,
                        _titleTopInset,
                        mediaQuery.padding.right +
                            OnboardingPageScaffold.horizontalPadding,
                        _titleBottomInset,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _measureContent(_titleKey, titleContent),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.only(
                      left:
                          mediaQuery.padding.left +
                          widget.bodyHorizontalPadding,
                      right:
                          mediaQuery.padding.right +
                          widget.bodyHorizontalPadding,
                    ),
                    sliver: SliverLayoutBuilder(
                      builder: (context, constraints) {
                        if (_contentHeight == null) {
                          _scheduleContentMeasurement();
                        }
                        final remaining =
                            constraints.viewportMainAxisExtent -
                            constraints.precedingScrollExtent;
                        return SliverToBoxAdapter(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: math.max(0, remaining),
                            ),
                            child: Column(
                              mainAxisAlignment: hasScrollingFooter
                                  ? MainAxisAlignment.spaceBetween
                                  : widget.isBodyCentered
                                  ? MainAxisAlignment.center
                                  : MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (widget.isBodyCentered)
                                  const SizedBox.shrink(),
                                _measureContent(_bodyKey, widget.body),
                                if (hasScrollingFooter)
                                  _buildFooter(mediaQuery, inline: true),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (hasPinnedFooter)
            if (isKeyboardOpen)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: availableHeight / 2),
                child: SingleChildScrollView(
                  child: _buildFooter(mediaQuery, inline: false),
                ),
              )
            else
              _buildFooter(mediaQuery, inline: false),
        ],
      ),
    );
  }

  Widget _buildFooter(MediaQueryData mediaQuery, {required bool inline}) {
    final horizontalInset = inline ? 0.0 : _footerInset;
    _footerSafeArea = mediaQuery.padding.bottom;
    return _measureContent(
      _footerKey,
      Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalInset + (inline ? 0 : mediaQuery.padding.left),
          _footerInset,
          horizontalInset + (inline ? 0 : mediaQuery.padding.right),
          _footerInset + _footerSafeArea,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < widget.actions.length; i++) ...[
              if (i > 0) const SizedBox(height: _footerSpacing),
              widget.actions[i],
            ],
          ],
        ),
      ),
    );
  }
}

class OnboardingAccountPrompt extends StatelessWidget {
  const OnboardingAccountPrompt({
    super.key,
    required this.question,
    required this.actionLabel,
    required this.onTap,
  });

  final String question;
  final String actionLabel;
  final FutureOr<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.componentColors;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Spacing.xs,
      children: [
        Text(
          question,
          textAlign: TextAlign.center,
          style: TextStyles.body.copyWith(color: colors.textLight),
        ),
        ButtonComponent(
          label: actionLabel,
          variant: ButtonComponentVariant.link,
          size: ButtonComponentSize.small,
          shouldSurfaceExecutionStates: false,
          onTap: onTap,
        ),
      ],
    );
  }
}
