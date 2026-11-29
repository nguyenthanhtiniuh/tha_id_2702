# tha_id_2702 — SQL Server & ERP Customization Repository

Kho lưu trữ mã nguồn SQL Server (`B10THACOIDACC`), script vận hành theo chi nhánh, tài liệu phân tích và bộ kiểm thử triển khai giữa các môi trường.

## Cấu trúc thư mục

- `01_Database_Objects/` — Mã nguồn các đối tượng DB chuẩn (`Stored Procedure`, `View`, `Function`, `Table`):
  - `00_System_Core/` — Tiện ích hệ thống, phân quyền, sinh bảng theo chi nhánh (`_CreateTableByBranch`, `usp_TINNT_*`, `usp_sys_*`, `ufn_sys_*`).
  - `01_API/` — Thủ tục Web API tích hợp.
  - `02_KeToan/` — Phân hệ Kế toán (`TaiSan_CCDC/`, `TinDung/`, `VAT/`).
  - `03_KeHoach_TaiChinh/` — Kế hoạch tài chính (`DoanhThu_LoiNhuan/`, `GiaVon_ChiPhi/`, `DongTien/`, `CanDoi_TaiSan_NguonVon/`, `ChiDauTu/`, `HopNhat/`).
  - `04_BCTC_HopNhat/` — Thuyết minh BCTC hợp nhất & tổng hợp chi phí/tài sản (`Tonghop_CPBH_CPQL/`, `Tonghop_Taisan/`).
- `02_Scripts_Adhoc/` — Script chạy tay phục vụ kiểm tra dữ liệu và xử lý theo chi nhánh:
  - `Check_DoiSoat/` — Truy vấn kiểm tra, đối soát số liệu (`I01_CCDC_KT/`, `I15`, `I20`, `I22`, `I30`, ...).
  - `Data_Migration_Fix/` — Script cập nhật, đổ dữ liệu, vá số liệu theo từng đơn vị (`I02`, `I14`, `I15`, `I21`, `I23`, `I24`, `I25`, `I26`, `I30`, `AllBranch`).
  - `Run_Batch/` — Script chạy tổng hợp giá vốn/chi phí theo kỳ hoặc toàn chi nhánh.
- `03_Testing_Deployment/` — Phục vụ test & bàn giao giữa các server (`BRAVO_SRV`, `THACOID_SRV`, `B00_FieldList/`, `Checklists/`, `Evidence/`).
- `04_Docs_Analysis/` — Tài liệu phân tích (`Analysis_Notes/`), sơ đồ luồng (`Diagrams/`), file Excel đối chiếu (`Reference_Data/`).
- `99_Archive/` — Lưu trữ tạm các bản `_bak`, `_test` cũ hoặc bản trùng trước khi dọn hẳn qua Git history.

## Quy ước đặt tên

- **Database Objects (`01_Database_Objects`)**: Đặt trùng khớp chính xác tên object trong SQL Server (VD: `usp_Kct_ListOfVATTaxAI.sql`), không gắn hậu tố `_bak`, `_v2`, `_2026xxxx` (dùng Git branch/commit để quản lý phiên bản).
- **Script chạy tay (`02_Scripts_Adhoc`)**: Ưu tiên đặt theo mẫu `<YYYYMMDD>_<MaChiNhanh>_<MoTa>.sql` hoặc `<MaChiNhanh>_<MoTa>.sql`, không dùng khoảng trắng hay ký tự đặc biệt.
- **Tài liệu & minh chứng**: Không dấu, phân tách bằng `_`.
