import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../data.dart';
import '../widgets.dart';

class NotebookScreen extends StatelessWidget {
  const NotebookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<String>(
          future: Store.i.readNotebook(),
          builder: (context, snap) {
            final text = snap.data ?? '';
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                BackHeader(
                  'Sổ tay (.md)',
                  sub: 'Từ mới, lỗi sai, câu mẫu — AI ghi mỗi ngày',
                  showBack: true,
                  trailing: IconButton.filled(
                    tooltip: 'Xuất / chia sẻ file .md',
                    onPressed: () {
                      final p = Store.i.notebookPath;
                      if (p != null) Share.shareXFiles([XFile(p, mimeType: 'text/markdown')], text: 'Sổ tay học Trung – Anh');
                    },
                    icon: const Icon(Icons.ios_share),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: Panel(
                    child: SingleChildScrollView(
                      reverse: true,
                      child: SelectableText(text, style: const TextStyle(fontSize: 14, height: 1.55)),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}
