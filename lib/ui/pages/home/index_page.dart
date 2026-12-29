import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'tab_news_page.dart';

class IndexPage extends StatelessWidget {
  IndexPage({super.key}) {
    Get.put(TabNewsPageController());
  }

  @override
  Widget build(BuildContext context) => TabNewsPage();
}
