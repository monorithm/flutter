import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Deadline notice', group: GalleryGroup.display, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final DateTime _start = DateTime.now();

  @override
  Widget build(BuildContext context) {
    String before(String date) => 'Send the evidence before $date';
    final send = MonoDeadlineNoticeAction(label: 'Send evidence', onPressed: () {});
    final confirm = MonoDeadlineNoticeAction(label: 'Confirm', onPressed: () {});
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          MonoDeadlineNotice(
            deadline: _start.add(const Duration(days: 6)),
            showTime: false,
            title: (date) => 'Confirm the return before $date',
            reference: 'Order 10421',
          ),
          MonoDeadlineNotice(
            deadline: _start.add(const Duration(hours: 47)),
            title: before,
            reference: 'Order 10433',
            action: send,
          ),
          MonoDeadlineNotice(deadline: _start.add(const Duration(hours: 5, minutes: 30)), title: before, action: send),
          MonoDeadlineNotice(
            deadline: _start.add(const Duration(seconds: 90)),
            title: (date) => 'This limit ends soon, on $date',
            action: confirm,
          ),
          MonoDeadlineNotice(
            deadline: _start.subtract(const Duration(days: 2)),
            title: before,
            endedTitle: (date) => 'The time to confirm ended on $date',
            reference: 'Order 10398',
            action: confirm,
          ),
          MonoDeadlineNotice(
            deadline: _start.add(const Duration(days: 3)),
            title: (date) => 'Pay before $date',
            timeZone: const MonoDeadlineNoticeZone('GMT+9', offset: Duration(hours: 9)),
          ),
        ],
      ),
    );
  }
}
