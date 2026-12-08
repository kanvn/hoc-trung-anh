# Học Trung Anh AI (Flutter · Android + iOS · Gemini / ChatGPT / DeepSeek / Qwen)

App học tiếng Trung + tiếng Anh theo ngữ cảnh công việc: công ty, bán hàng, sản xuất, giày, vải, thực phẩm, dung môi/hoá chất, Lab/QA/ISO.

## Tính năng
- **Bộ từ soạn sẵn (offline, không cần AI)**: mỗi chủ đề 500 từ có pinyin, nghĩa Việt/Anh, câu ví dụ — nguồn ở `tools/words_src/`, chạy `python3 tools/build_words.py` để tạo `assets/words/`. Đã có: Lab · QA/QC, Dung môi · hoá chất, Giày · da · đế, Vải · dệt may, Sản xuất · chuyền, Bán hàng · báo giá, Công ty · văn phòng, Thực phẩm · tiếp khách, Hệ thống ISO · tuân thủ, Kiểm xưởng · audit, Bán vải, Bán thực phẩm, Nhựa · bao bì nhựa.
- **Mỗi chủ đề 500 từ flashcard**: AI tạo từng đợt 25 từ (xoay vòng nhóm từ, độ khó tăng dần, không trùng), nút "Tạo đủ 500 từ"; từ mới mở 20 từ/ngày/chủ đề.
- **Bài AI hằng ngày**: Gemini tự soạn 8 từ + hội thoại + 3 câu luyện nói, bám theo lỗi sai gần đây.
- **Thẻ từ HSK / English**: lặp lại ngắt quãng (SM-2), có phát âm, ví dụ Trung–Anh–Việt.
- **Lịch sử học thẻ**: lưu mọi lượt ôn (ngày giờ, Quên/Khó/Nhớ/Dễ), tỉ lệ nhớ 7 ngày, danh sách thẻ hay quên, lịch sử từng thẻ.
- **Chủ đề**: Công ty, Bán hàng, Sản xuất, Giày, Vải, Thực phẩm, Dung môi, Lab/QA, **Hệ thống ISO, Kiểm xưởng, Bán vải, Bán thực phẩm, Nhựa, Túi xách · ba lô, Bán giày, Phụ kiện**, HSK.
- **Kho 500 câu mỗi chủ đề**: AI soạn dần 40 câu/lần (tiếng Trung giản thể + pinyin + dịch Việt/Anh) theo 20 tình huống xoay vòng, tới đủ 500 câu; nghe liên tục, đánh dấu đã thuộc, thêm vào thẻ, luyện nói.
- **Giọng đọc**: chọn tiếng phổ thông Trung Quốc đại lục hoặc Đài Loan, nam/nữ, trẻ em / thanh niên / trung niên / người già, trầm/bổng, tốc độ, chọn giọng cụ thể của máy. Mỗi bạn AI trong nhóm chat có giọng riêng.
- **Luyện pinyin & viết**: bảng thanh mẫu, vận mẫu, 4 thanh (chạm để nghe); **ghép âm + vần + thanh** (tự ghép, xem chữ ví dụ, nghe đủ 4 thanh; hoặc nghe rồi ghép để kiểm tra); nhìn chữ Hán → gõ pinyin; nghe → gõ pinyin (gõ số hoặc bấm nút dấu thanh); sai tự ghi sổ lỗi; luyện viết theo thứ tự nét.
- **Gia sư 3 phần** (Hội thoại): mỗi lượt AI (1) sửa lỗi câu vừa nói, (2) trả lời tự nhiên kèm pinyin, (3) hỏi một câu mở để nói tiếp; có chế độ "Giáo viên bản xứ · nói chuyện tự do".
- **Từ vựng HSK 3.0 có sẵn** (10.969 từ, cấp 1–6 và 7–9, không cần mạng): tìm theo chữ/pinyin/tiếng Anh, "Học 20 từ" đưa vào thẻ (có API key thì AI thêm nghĩa Việt + câu ví dụ). Dữ liệu: drkameleon/complete-hsk-vocabulary (MIT).
- **Pinyin tô màu theo thanh** ở mọi màn hình (1 đỏ, 2 cam, 3 xanh lá, 4 xanh dương).
- **Luyện nghe thanh điệu**: nghe 1 hoặc 2 âm tiết → chọn thanh, xem đường cao độ chuẩn.
- **Đọc văn bản**: dán đoạn tiếng Trung → pinyin trên đầu chữ (offline theo bộ HSK) hoặc AI tách từ + dịch từng câu; chạm từ để tra, thêm thẻ, xem nét.
- **Giọng AI offline** (khuyên dùng): mô hình Kokoro v1.1 tiếng Trung chạy ngay trong điện thoại qua sherpa-onnx; tải 1 lần ~140 MB, 55 giọng nữ + 45 giọng nam, đọc câu nào cũng được, không cần mạng / key / lượt. Mỗi nhân vật trong nhóm chat tự có giọng riêng.
- **Chỉnh giọng nâng cao**: nguồn giọng máy (offline) hoặc **giọng AI Gemini / ChatGPT** (tự nhiên, không rè; làm được giọng Đài Loan, Hồng Kông, người già, trẻ em, kiểu nói giáo viên / phát thanh viên / thân mật / tự mô tả); 8 mẫu giọng nhanh; tốc độ, trầm/bổng, âm lượng; đọc lặp 1–3 lần; nghe chậm ngắt từng chữ; chọn bộ đọc (engine) và từng giọng của máy, nghe thử.
- **Karaoke**: dán lời bài hát (kèm link YouTube) hoặc AI sáng tác bài mới; lời có pinyin + nghĩa, chạy theo nhạc (canh lời bằng cách bấm theo nhịp), đọc mẫu từng dòng, hát vào micro để chấm điểm.
- **Chạy không cần AI** (bật trong Cài đặt, hoặc tự chạy khi chưa có key): bài hằng ngày từ bộ HSK; luyện nói lấy câu có sẵn và chấm bằng so chữ máy nghe được; hội thoại theo kịch bản có sẵn (gợi ý câu, sửa theo câu mẫu); giọng máy (thiếu giọng Đài Loan thì tự đọc giọng phổ thông).
- **Tải trước giọng AI**: khi còn lượt, tạo sẵn giọng AI cho từ, câu ví dụ, kho câu và lưu lâu dài trên máy → nghe offline mãi, không tốn lượt.
- **Nhân vật AI**: tải ảnh đại diện lên cho gia sư và từng bạn trong nhóm chat, chọn giọng riêng (vùng, nam/nữ, tuổi, giọng AI offline cụ thể).
- **Nhận dạng giọng nói**: hiện mức micro khi đang nghe, tự dừng khi ngừng nói (1–5 giây, chỉnh được), lọc tiếng ồn 3 mức (bỏ tiếng đệm 嗯/啊, câu nghe không chắc, tiếng quá nhỏ), máy thiếu tiếng Trung Đài Loan thì nhận dạng bằng tiếng Trung đại lục.
- **Chat với mọi người** (người thật): tin nhắn tiếng Trung tự gắn pinyin, bật/tắt bản dịch (gửi kèm dịch bằng AI hoặc bấm dịch từng tin), ghim tin, thả cảm xúc, trả lời, gửi ảnh, nói thay gõ, nhiều phòng, gọi video bằng link Jitsi. Máy chủ là Apps Script trên Google của chủ nhóm (`apps_script/chat/Code.gs`): tin lưu trong Google Sheet, ảnh lưu trong Drive; chủ tạo mã mời / khoá thành viên.
- **Luyện đọc & nhớ pinyin** (tab Nhớ): âm đầu, vần, âm ghép — nhìn pinyin đọc to cho máy chấm hoặc tự chấm; mục hay sai được ôn lại nhiều hơn.
- **Khoá mật khẩu**: mật khẩu ≥ 6 ký tự băm SHA-256 nhiều vòng có muối; khoá ngay / sau 1 / 5 phút khi rời app; sai 5 lần khoá tạm, càng sai càng lâu.
- **Karaoke từ YouTube**: dán link → AI Gemini chép lời theo dòng kèm thời gian, pinyin, nghĩa → lời tự chạy theo nhạc; nút tìm bài karaoke trên YouTube.
- **Dữ liệu trên máy**: mọi thứ tải về (giọng AI, lời YouTube/karaoke, ảnh…) được lưu lại, lần sau không tải lại; màn quản lý dung lượng; xoá thì hỏi có giữ dữ liệu không; gỡ app thì Android hỏi giữ dữ liệu (hasFragileUserData) và Google tự sao lưu thẻ/lịch sử/cài đặt.
- **Hỏi AI 1 lần, lưu mãi**: tra từ, chữ Hán, đọc văn bản, chụp dịch, chấm nói, dịch tin nhắn, gợi ý trả lời, nghĩa từ HSK… đều lưu kết quả trên máy; hỏi lại đúng câu đó thì lấy ngay, không gọi AI. Truyện AI và bài nghe đã tạo được lưu để mở lại (nút 🔖), bài nghe còn dùng làm kịch bản hội thoại offline.
- **Ôn tập mỗi khi mở app**: có thẻ đến hạn thì mở thẳng màn hình ôn (bật/tắt trong Cài đặt).
- **Sao lưu / khôi phục**: xuất toàn bộ thẻ, lịch sử, kho câu, sổ tay ra file .json (gửi Drive/Zalo), đổi máy thì mở lại.
- **Hội thoại nhập vai** với gia sư AI, sửa từng câu, chấm điểm.
- **Luyện nói & chấm phát âm**: nói vào micro → Gemini chấm từng từ, gợi ý sửa.
- **Sổ tay Markdown (.md)**: AI tự ghi từ mới, lỗi sai, câu sửa mỗi ngày; xuất ra Drive/Zalo.
- **Luyện nghe**: nghe → gõ lại (chữ Hán hoặc pinyin), nghe → chọn nghĩa, sắp xếp chữ, chép chính tả câu (tô xanh/đỏ từng chữ), hội thoại nghe hiểu do AI tạo.
- **YouTube**: dán link, Gemini chép lời từng câu + pinyin + dịch, mở video đúng giây, chép chính tả.
- **Nhóm chat 4 người**: Kan + 2 bạn AI (đồng nghiệp TQ, khách Đài Loan / auditor, merchandiser) + Gia sư sửa lỗi; mỗi người một giọng.
- **Truyện AI**: truyện ngắn dùng từ đã học, chạm từ để tra & thêm thẻ.
- **Chụp ảnh dịch**: nhãn hoá chất, MSDS, báo cáo test, thực đơn → AI đọc, tóm tắt, tách từ.
- **Chữ Hán**: bộ thủ, thành phần, âm Hán Việt, mẹo nhớ, xem thứ tự nét và tự viết (Hanzi Writer).
- **Tiến độ**: mục tiêu lượt học/ngày, lịch hoạt động 15 tuần, đếm ngược ngày thi.
- **Tài khoản học**: nhiều người dùng chung máy, mỗi tài khoản lưu riêng thẻ, kho câu, lịch sử, sổ tay, chuỗi ngày.
- **Từ điển**: tra bằng tiếng Việt / chữ Hán / pinyin / tiếng Anh (AI), âm Hán Việt, ví dụ, từ liên quan; sổ từ của tôi (lọc chủ đề, sắp xếp, chuyển bộ thẻ, xoá).
- **Flashcard theo bộ chủ đề**, học trước thẻ sắp đến hạn.
- **Giọng Hồng Kông (Quảng Đông)**, Đài Loan, đại lục; tuỳ chọn chữ phồn thể.
- **Tên gia sư AI** tuỳ đặt (vd. A Lý).
- **Cài đặt**: chọn nhà cung cấp AI (Google Gemini, ChatGPT, DeepSeek, Qwen, Claude, Groq, OpenRouter, Tuỳ chỉnh), nhập key + chọn model riêng cho từng loại. Chép lời YouTube chỉ chạy với Gemini.

## Cách 1 — Build APK trên Mac
1. Cài Android Studio (mở 1 lần, chọn Standard để tải Android SDK).
2. Cài Flutter: `brew install --cask flutter` rồi `flutter doctor --android-licenses` (gõ y).
3. Bấm đúp file `build_apk.command` (lần đầu có thể phải chuột phải → Open).
   Xong sẽ có `HocTrungAnh.apk` ngay trong thư mục này.

Bản iPhone: cài thêm Xcode, chạy `build_apk.command` một lần (để tạo thư mục ios/), rồi `open ios/Runner.xcworkspace`, chọn Team (Apple ID) và bấm Run với iPhone cắm cáp.

## Cách 2 — Để GitHub build (không cần cài gì)
1. Tạo repo mới trên github.com, upload toàn bộ thư mục này (kể cả thư mục `.github`).
2. Vào tab **Actions** → chờ "Build APK" chạy xong (~6–8 phút).
3. Mở lần chạy đó → mục **Artifacts** → tải `HocTrungAnh-apk` (file zip chứa APK).

## Cài lên điện thoại Android
Gửi file APK sang điện thoại → mở → cho phép "Cài ứng dụng không rõ nguồn gốc" → Cài đặt.
Mở app → bánh răng (Cài đặt) → chọn nhà cung cấp AI → dán API key → Kiểm tra.

## Ghi chú
- Phát âm dùng giọng đọc có sẵn của máy (Google TTS). Nếu không đọc được tiếng Trung, vào Cài đặt Android → Đầu ra văn bản sang lời nói → tải gói tiếng Trung.
- Nhận dạng giọng dùng bộ nhận dạng có sẵn của máy (Google). Chấm phát âm dựa trên chữ máy nghe được, nên chủ yếu bắt được từ đọc sai; thanh điệu chỉ đánh giá gần đúng.
- Key lưu trên máy. Nếu đưa lên Google Play / App Store, nên chuyển sang Firebase AI Logic để không lộ key.
