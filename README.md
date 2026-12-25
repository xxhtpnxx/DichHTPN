# DichHTPN

Tweak dịch chữ và ảnh trên màn hình sang tiếng Việt, bật từ Control Center. Viết cho iOS 16.5 rootless (Dopamine), nhắm tới iOS 15 trở lên.

| Nút | Làm gì |
| :-- | :-- |
| Dịch màn hình | Dịch hết chữ đang thấy, đè đúng vị trí |
| Dịch vùng chọn | Kéo khung quanh chỗ cần dịch |
| Dịch trực tiếp | Theo dõi một vùng, chữ đổi thì dịch lại; bấm nút lần nữa để tắt |

**Dịch vùng chọn:** vẽ khung xong vẫn kéo góc, kéo cạnh hoặc dời được. Thanh công cụ có Dịch, Chép chữ, Chép ảnh, Trực tiếp, Hủy. Bảng kết quả có sao chép bản dịch, chép gốc, nghe đọc và đè lên ảnh.

**Dịch màn hình:** chạm chữ để xem gốc, nhấn giữ để chép một đoạn, hoặc dùng thanh dưới cùng để chép hết.

<img src="docs/preview/tools.png" width="240"> <img src="docs/preview/card.png" width="240">

## Cài

1. Cài CCSupport (repo `https://opa334.github.io`) và PreferenceLoader.
2. Mở mục **Releases**, tải file `.deb`, mở bằng Sileo hoặc Filza, rồi respring.
3. Vào **Cài đặt → Trung tâm điều khiển**, thêm ba nút.
4. Vào **Cài đặt → DichHTPN**, bấm **Thử dịch một câu**.

## Build

Mỗi lần đẩy code lên `main`, GitHub Actions tự build và đưa `.deb` lên Releases. Trên máy Mac có Theos và SDK 16.5: `make package FINALPACKAGE=1`.

## Cần biết

- Đọc chữ chạy trên máy. **Chữ đọc được sẽ gửi tới dịch vụ dịch bạn chọn**; ảnh thì không gửi.
- Mặc định dịch bằng MyMemory: miễn phí, không cần key, khoảng 5000 ký tự mỗi ngày. Dùng nhiều thì nhập key Gemini miễn phí.
- "Google miễn phí" là địa chỉ không chính thức, hay bị chặn (lỗi 429).
- API key lưu trên máy dạng chữ thường.
- Chưa đọc được chữ Nhật viết dọc trong truyện tranh.
