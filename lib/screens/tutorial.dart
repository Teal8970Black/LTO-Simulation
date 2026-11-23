import 'package:flutter/material.dart';

class SimpleSlideshow extends StatefulWidget {
  const SimpleSlideshow({super.key});

  @override
  State<SimpleSlideshow> createState() => _SimpleSlideshowState();
}

class _SimpleSlideshowState extends State<SimpleSlideshow> {
  static const String _backgroundAsset = 'assets/tiles/tutorial_background.jpg';

  static const List<_TutorialSlide> _slides = [
    _TutorialSlide(
      title: 'SIGNS, SIGNALS\nAND MARKINGS',
      action: 'Use the arrow keys at the bottom of the screen to move between slides.',
      isTitle: true,
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNS & ROAD MARKINGS VIOLATIONS',
      title: 'Regulatory Signs',
      imageAsset: 'assets/tiles/Slide2.png',
      description:
          'Stop, Yield, No Entry, turn restrictions, No U-turn, '
          'No Overtaking, and Directional signs regulate what drivers may do.',
      action:
          'Follow the sign. Stop fully where required, obey turn and '
          'entry restrictions, and yield when directed.',
      penalty: 'PHP 1,000 for disregarding traffic signs.',
      score: '-15 pts: Stop / No Entry; -10 pts: Turn / Yield signs.',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNS & ROAD MARKINGS VIOLATIONS',
      title: 'Parking & Obstruction Signs',
      imageAsset: 'assets/tiles/Slide3.png',
      description:
          'No Parking, No Stopping, and No Waiting restrictions '
          'apply. Do not block intersections, driveways, or fire hydrants '
          '(within 4 m).',
      action:
          'Park only where permitted. Keep intersections, driveways, '
          'and fire hydrants clear.',
      penalty:
          'PHP 1,000, plus applicable LGU / MMDA towing and clamping fees.',
      score: '-5 pts.',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNS & ROAD MARKINGS VIOLATIONS',
      title: 'Speed Limit Signs',
      imageAsset: 'assets/tiles/Slide4.png',
      description:
          'Follow the posted limit. The guide lists RA 4136 defaults '
          'of 80 km/h on open highways, 30-40 km/h in cities, and 20 km/h '
          'at intersections.',
      action:
          'Stay within the posted limit and slow further when road, '
          'traffic, or weather conditions require it.',
      penalty: 'PHP 1,000, or PHP 2,000-10,000 for reckless driving.',
      score: '-10 pts: 1–20 km/h over; -25 pts: more than 20 km/h over.',
      law: 'RA 4136 Sec. 35 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNS & ROAD MARKINGS VIOLATIONS',
      title: 'Pavement Markings',
      imageAsset: 'assets/tiles/Slide5.png',
      description:
          'Examples include solid white or double yellow lines, '
          'yellow boxes, and pedestrian lanes.',
      action:
          'Do not cross restricted lines, stop in a yellow box, or block '
          'a pedestrian lane. Do not overtake across double yellow lines.',
      penalty: 'PHP 1,000 (DTS); PHP 2,000+ for overtaking on double yellow.',
      score: '-5 pts: Solid white / yellow box; -15 pts: Double yellow line.',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNS & ROAD MARKINGS VIOLATIONS',
      title: 'Warning & Informative Signs',
      imageAsset: 'assets/tiles/Slide6.png',
      description:
          'These include sharp curve, pedestrian or school zone, '
          'PWD crossing, road work, and destination signs.',
      action:
          'Notice and follow warnings. Slow down near hazards and yield '
          'to pedestrians, especially at school zones and crossings.',
      penalty:
          'Advisory; PHP 1,000+ if failure to heed causes a hazard or '
          'violation.',
      score: '-10 pts: Failing to yield at a pedestrian / school zone.',
      law: 'DPWH Standards / RA 4136',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNAL LIGHTS & ARROW SIGNALS',
      title: 'Steady Red Light',
      imageAsset: 'assets/tiles/Slide7.png',
      description: 'A steady red signal requires a complete stop.',
      action:
          'Stop behind the stop line or crosswalk. Turn right on red '
          'only when a sign permits it, and only after stopping fully.',
      penalty:
          'Disregarding signal lights is penalized as disregarding '
          'traffic signs (PHP 1,000, according to the guide).',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNAL LIGHTS & ARROW SIGNALS',
      title: 'Flashing Red Light',
      imageAsset: 'assets/tiles/Slide8.png',
      description: 'A flashing red signal must be treated like a STOP sign.',
      action:
          'Stop fully, yield to cross traffic and pedestrians, then '
          'proceed when it is safe.',
      penalty:
          'Disregarding signal lights is penalized as disregarding '
          'traffic signs (PHP 1,000, according to the guide).',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNAL LIGHTS & ARROW SIGNALS',
      title: 'Steady Yellow Light',
      imageAsset: 'assets/tiles/Slide9.png',
      description:
          'A steady yellow light warns that the signal is changing '
          'to red.',
      action:
          'Slow down and prepare to stop. Do not speed up to beat the '
          'light.',
      penalty:
          'Disregarding signal lights is penalized as disregarding '
          'traffic signs (PHP 1,000, according to the guide).',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNAL LIGHTS & ARROW SIGNALS',
      title: 'Flashing Yellow Light',
      imageAsset: 'assets/tiles/Slide10.png',
      description: 'A flashing yellow light means proceed with caution.',
      action:
          'Slow down and check all directions before entering or crossing '
          'the intersection.',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNAL LIGHTS & ARROW SIGNALS',
      title: 'Steady / Flashing Green Light',
      imageAsset: 'assets/tiles/Slide11.png',
      description:
          'A green signal permits movement when the intersection '
          'is clear.',
      action:
          'Proceed only when safe. Yield to pedestrians and vehicles '
          'still clearing the intersection.',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNAL LIGHTS & ARROW SIGNALS',
      title: 'Green Arrow',
      imageAsset: 'assets/tiles/Slide12.png',
      description:
          "An illuminated green arrow provides a protected turn in "
          "the arrow's direction while oncoming traffic is held on red.",
      action:
          "Turn only in the arrow's direction. Check that the way is "
          'clear of pedestrians and obstacles.',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
    _TutorialSlide(
      section: 'TRAFFIC SIGNAL LIGHTS & ARROW SIGNALS',
      title: 'Red / Flashing Yellow Arrow',
      imageAsset: 'assets/tiles/Slide13.png',
      description:
          'A red arrow means the turn is not allowed. A flashing '
          'yellow arrow allows a turn only after yielding.',
      action:
          'Do not turn on a red arrow. On a flashing yellow arrow, yield '
          'to oncoming traffic and pedestrians before turning.',
      law: 'RA 4136 / LTO JAO 2014-01',
    ),
  ];

  final PageController _pageController = PageController();
  int _currentPage = 0;

  void _goToPage(int page) {
    if (page < 0 || page >= _slides.length) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  void _finishTutorial() {
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _currentPage == _slides.length - 1;

    return Scaffold(
      backgroundColor: const Color(0xFF14212B),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF14212B), Color(0xFF263B49)],
              ),
            ),
          ),
          Image.asset(_backgroundAsset, fit: BoxFit.cover),
          ColoredBox(color: Colors.black.withValues(alpha: 0.28)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'TRAFFIC RULES TUTORIAL',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                      Text(
                        '${_currentPage + 1} / ${_slides.length}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _slides.length,
                      onPageChanged: (index) {
                        setState(() => _currentPage = index);
                      },
                      itemBuilder: (context, index) {
                        return _SlideContent(slide: _slides[index]);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _NavigationButton(
                        icon: Icons.arrow_back,
                        label: 'Previous slide',
                        onPressed: _currentPage > 0
                            ? () => _goToPage(_currentPage - 1)
                            : null,
                      ),
                      const Spacer(),
                      if (isLastPage)
                        ElevatedButton.icon(
                          onPressed: _finishTutorial,
                          icon: const Icon(Icons.check),
                          label: const Text('Finished'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2EAD67),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 14,
                            ),
                          ),
                        )
                      else
                        _NavigationButton(
                          icon: Icons.arrow_forward,
                          label: 'Next slide',
                          onPressed: () => _goToPage(_currentPage + 1),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlideContent extends StatelessWidget {
  const _SlideContent({required this.slide});

  final _TutorialSlide slide;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 620;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 760,
              maxHeight: constraints.maxHeight,
            ),
            child: slide.isTitle
                ? _TitleSlideContent(slide: slide, compact: compact)
                : Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFFB7F3FF),
                          Color(0xFF42B7F5),
                          Color(0xFF234C78),
                        ],
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x663DAEFF),
                          blurRadius: 22,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Card(
                      margin: EdgeInsets.zero,
                      color: const Color(0xFF102A45),
                      elevation: 12,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(compact ? 12 : 20),
                        child: Column(
                          children: [
                            if (slide.section != null) ...[
                              Text(
                                slide.section!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF8CDBFF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              SizedBox(height: compact ? 4 : 6),
                            ],
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: const Color(0xFFF2F8FF),
                                fontSize: compact
                                    ? (slide.isTitle ? 24 : 20)
                                    : (slide.isTitle ? 28 : 23),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (slide.imageAsset != null) ...[
                              SizedBox(height: compact ? 6 : 10),
                              Expanded(
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 560,
                                    ),
                                    child: AspectRatio(
                                      aspectRatio: 4 / 3,
                                      child: Container(
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFDCE8F1),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFF6FB8E2),
                                          ),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: Image.asset(
                                          slide.imageAsset!,
                                          fit: BoxFit.fill,
                                          errorBuilder:
                                              (
                                                context,
                                                error,
                                                stackTrace,
                                              ) => const Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .add_photo_alternate_outlined,
                                                    size: 48,
                                                    color: Color(0xFF647985),
                                                  ),
                                                  SizedBox(height: 8),
                                                  Text(
                                                    'Image will be added here',
                                                    style: TextStyle(
                                                      color: Color(0xFF526570),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (slide.description != null) ...[
                              SizedBox(height: compact ? 6 : 10),
                              Text(
                                slide.description!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFFE0ECF7),
                                  fontSize: 14,
                                  height: 1.25,
                                ),
                              ),
                            ],
                            SizedBox(height: compact ? 6 : 8),
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(compact ? 8 : 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF173B5A),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFF3E83B1),
                                ),
                              ),
                              child: Text(
                                slide.action,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFFF0F7FF),
                                  fontSize: 13,
                                  height: 1.25,
                                ),
                              ),
                            ),
                            if (slide.penalty != null ||
                                slide.score != null) ...[
                              SizedBox(height: compact ? 4 : 6),
                              _InfoText(
                                label: 'Fine / penalty',
                                text: slide.penalty,
                                compact: compact,
                              ),
                              _InfoText(
                                label: 'Simulation score',
                                text: slide.score,
                                compact: compact,
                              ),
                            ],
                            if (slide.law != null) ...[
                              SizedBox(height: compact ? 4 : 6),
                              Text(
                                'Reference: ${slide.law}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF9FB8CC),
                                  fontSize: 10,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}

class _TitleSlideContent extends StatelessWidget {
  const _TitleSlideContent({required this.slide, required this.compact});

  final _TutorialSlide slide;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(height: compact ? 40 : 56),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 20,
            vertical: compact ? 10 : 14,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF173B5A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF63C9F3)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'ROAD AND TRAFFIC RULES',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: const Color(0xFFB8D7F2),
                fontSize: compact ? 30 : 34,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                slide.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: const Color(0xFFB8D7F2),
                  fontSize: compact ? 78 : 114,
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                  shadows: const [
                    Shadow(
                      color: Color(0x99000000),
                      blurRadius: 10,
                      offset: Offset(1, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.arrow_back, color: Color(0xFF9DE6FF), size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                slide.action,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFF0F7FF),
                  fontSize: 13,
                  height: 1.25,
                  shadows: [
                    Shadow(
                      color: Color(0x99000000),
                      blurRadius: 6,
                      offset: Offset(1, 2),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward, color: Color(0xFF9DE6FF), size: 20),
          ],
        ),
      ],
    );
  }
}

class _InfoText extends StatelessWidget {
  const _InfoText({
    required this.label,
    required this.text,
    required this.compact,
  });

  final String label;
  final String? text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: compact ? 2 : 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: text),
          ],
        ),
        style: const TextStyle(
          color: Color(0xFFFFD3C7),
          fontSize: 12,
          height: 1.2,
        ),
      ),
    );
  }
}

class _NavigationButton extends StatelessWidget {
  const _NavigationButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      onPressed: onPressed,
      tooltip: label,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFF34576B),
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.white24,
        disabledForegroundColor: Colors.white54,
        minimumSize: const Size(52, 52),
      ),
    );
  }
}

class _TutorialSlide {
  const _TutorialSlide({
    required this.title,
    required this.action,
    this.imageAsset,
    this.description,
    this.section,
    this.penalty,
    this.score,
    this.law,
    this.isTitle = false,
  });

  final String title;
  final String? imageAsset;
  final String? description;
  final String action;
  final String? section;
  final String? penalty;
  final String? score;
  final String? law;
  final bool isTitle;
}