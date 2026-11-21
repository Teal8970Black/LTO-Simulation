import 'dart:async';
import 'package:flutter/material.dart';

class SimpleSlideshow extends StatefulWidget {
  const SimpleSlideshow({super.key});

  @override
  State<SimpleSlideshow> createState() => _SimpleSlideshowState();
}

class _SimpleSlideshowState extends State<SimpleSlideshow> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  Timer? _timer;

  // Replace these with your own image assets, network URLs, or custom widgets
  final List<Color> _slides = [
    Colors.blueAccent,
    Colors.deepPurpleAccent,
    Colors.teal,
  ];

  @override
  void initState() {
    super.initState();
    // Automatically advance the slide every 3 seconds
    _timer = Timer.periodic(const Duration(seconds: 3), (Timer timer) {
      if (_currentPage < _slides.length - 1) {
        _currentPage++;
      } else {
        _currentPage = 0; // Loop back to the first slide
      }

      if (_pageController.hasClients) {
        _pageController.animateToPage(
          _currentPage,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel(); // Always cancel timers to avoid memory leaks
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // 1. The Slideshow View
          PageView.builder(
            controller: _pageController,
            itemCount: _slides.length,
            onPageChanged: (int index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemBuilder: (context, index) {
              return Container(
                color: _slides[index],
                child: Center(
                  child: Text(
                    'Slide ${index + 1}',
                    style: const TextStyle(fontSize: 32, color: Colors.white),
                  ),
                ),
              );
            },
          ),

          // 2. The Dot Indicators
          Padding(
            padding: const EdgeInsets.only(bottom: 32.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_slides.length, (index) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 4.0),
                  height: 10,
                  width: _currentPage == index ? 24 : 10,
                  decoration: BoxDecoration(
                    color: _currentPage == index ? Colors.white : Colors.white54,
                    borderRadius: BorderRadius.circular(5),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
