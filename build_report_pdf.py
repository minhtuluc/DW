"""
build_report_pdf.py
Sinh lai bao cao Nhom_HN/01_baocao.pdf tu HTML chuan in A4 qua Microsoft Edge Headless,
nhung truc tiep 5 anh PNG trong Nhom_HN/05_dashboard/ va dong bo 100% voi ma nguon SQL/Pentaho/Test.
"""
import base64
import html
import os
import shutil
import subprocess
import tempfile

ROOT = os.path.dirname(os.path.abspath(__file__))
NHOM_DIR = os.path.join(ROOT, "Nhom_HN")
DASH_DIR = os.path.join(NHOM_DIR, "05_dashboard")
OUT_PDF = os.path.join(NHOM_DIR, "01_baocao.pdf")
TMP_HTML = os.path.join(tempfile.gettempdir(), "pjico_baocao.html")


def b64_img(filename):
    p = os.path.join(DASH_DIR, filename)
    with open(p, "rb") as f:
        return "data:image/png;base64," + base64.b64encode(f.read()).decode("ascii")


def find_edge():
    candidates = [
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    ]
    for c in candidates:
        if os.path.exists(c):
            return c
    raise FileNotFoundError("Microsoft Edge or Chrome not found for headless PDF rendering.")


MATRIX_ROWS = [
    (1, "Tổng quan", "OLTP và OLAP (2–10)", "Bắt buộc", "Chương 3: Bảng so sánh hệ thống hợp đồng/API tác nghiệp (OLTP) và Core/View phân tích (OLAP) áp vào PJICO."),
    (2, "Tổng quan", "Mục tiêu của DWH (16)", "Bắt buộc", "Chương 3: Đủ 5 mục tiêu (Core duy nhất; Index+Columnstore; 8 mart.vw_*; 5 lớp idempotent; Excel Dashboard live)."),
    (3, "Tổng quan", "BI xây trên DWH (18–19)", "Bắt buộc", "05_dashboard/PJICO_DWH_Dashboard.xlsx + 5 ảnh PNG chỉ đọc từ mart.vw_* (0 truy vấn trực tiếp core.* hay staging)."),
    (4, "Tổng quan", "Data Lake và DWH (21–23)", "Câu hỏi báo cáo", "Chương 10 – Câu 1: Giải thích vì sao C:\\staging mới là persistent file staging chứ chưa phải Data Lake."),
    (5, "Kiến trúc tầng", "Staging: landing zone (36–43, 82)", "Bắt buộc", "Cây thư mục C:\\staging\\, etl.FileLog, di chuyển inbox → processed\\yyyyMMdd\\ thay truncate; Chương 3 giải thích khác biệt với staging bảng."),
    (6, "Kiến trúc tầng", "Core: single point of truth (31–35, 81–82)", "Bắt buộc", "CSDL PJICO_DWH schema core; quy tắc chi trả nằm ở DimPayoutTier, usp_CommitWeatherBatch & usp_RecalculatePayouts; ERD Chương 4."),
    (7, "Kiến trúc tầng", "Data Mart: tập con theo nghiệp vụ (44–49)", "Bắt buộc", "02_sql/05_mart_views.sql: 8 View trong schema mart cho 4 phòng ban (Bồi thường, Pháp chế, Định phí, Dữ liệu)."),
    (8, "Kiến trúc tầng", "CSDL quan hệ, PK/FK (50–56)", "Bắt buộc", "02_sql/02_dim.sql & 03_fact.sql: PK, FK, UNIQUE constraint đầy đủ trên SQL Server Express."),
    (9, "Kiến trúc tầng", "CSDL in-memory (58–62)", "Câu hỏi báo cáo", "Chương 10 – Câu 2: Phân tích có nên dùng In-Memory OLTP cho Core PJICO (giới hạn Express, dữ liệu OLAP 620k dòng)."),
    (10, "Kiến trúc tầng", "Thao tác OLAP: slice, dice, drill (63–70)", "Bắt buộc", "Sheet 05_PivotTable_OLAP + 05_pivottable_olap.png: Excel PivotTable & 3 Slicers lọc Điểm/Năm/Trạng thái, drill-down Năm → Tháng → Ngày."),
    (11, "Kiến trúc tầng", "MOLAP, ROLAP, tabular model (65, 70)", "Câu hỏi báo cáo", "Chương 10 – Câu 3: So sánh ROLAP (View hiện tại) với MOLAP/Tabular và điều kiện PJICO cần dựng Cube SSAS."),
    (12, "Kiến trúc tầng", "ODS (72–79)", "Bắt buộc", "mart.vw_ThoiTietHienTai trả trạng thái mới nhất từng điểm×nguồn; Chương 3 so sánh với ODS tác nghiệp thật."),
    (13, "Mô hình chiều", "Fact, Dimension, star schema (84–111)", "Bắt buộc", "Sơ đồ ERD Chương 4: 3 Fact chính + 1 Fact điểm cộng + 7 Dim trên PJICO_DWH."),
    (14, "Mô hình chiều", "Snowflake schema (112–116)", "Bắt buộc", "Chương 4: DimLocation giữ phẳng Điểm → Tỉnh → Vùng; giải thích lý do không snowflake."),
    (15, "Mô hình chiều", "Additivity (117–126)", "Bắt buộc", "Chương 4: Bảng phân loại từng độ đo (Precip_mm semi theo nguồn/không cộng giữa 4 điểm, Temperature_C non-additive, PayoutAmount additive)."),
    (16, "Mô hình chiều", "NULL trong Fact (127–131)", "Bắt buộc", "Chương 4: Độ đo thiếu để NULL; bảng thực đo AVG(Temperature_C) giữ NULL vs thay 0 trên OM/METAR/NP (621.964 dòng)."),
    (17, "Mô hình chiều", "Fact lũy kế YTD (132–133)", "Bắt buộc", "05_mart_views.sql (mart.vw_ChiTra): LuyKeNam_VND tính động bằng SUM() OVER (PARTITION BY ContractNo_DD, YearNumber ...)."),
    (18, "Mô hình chiều", "Transactional fact (134–136)", "Nâng cao (Tùy chọn)", "Nhóm chọn thực hiện #22 (FactContractCoverage); dữ liệu XML thô C:\\staging\\awc\\ sẵn sàng mở rộng FactMetarReport."),
    (19, "Mô hình chiều", "Periodic snapshot fact (137–139)", "Bắt buộc", "FactWeatherHourly (621.964 dòng) và FactWeatherDaily (25.944 dòng)."),
    (20, "Mô hình chiều", "Accumulating snapshot fact (140–142)", "Bắt buộc", "FactPayoutEvent (80 dòng) cập nhật EventEndDateKey, ClosedDateKey, EventDays, PayoutRate, Status theo tiến trình đợt nắng nóng."),
    (21, "Mô hình chiều", "4 bước thiết kế Fact (151–154, 164–173)", "Bắt buộc", "Chương 4: Trình bày tường minh 4 bước (Quy trình → Grain → Dim → Fact) cho cả 4 bảng Fact."),
    (22, "Mô hình chiều", "Factless fact (155–158)", "Nâng cao (+5đ)", "core.FactContractCoverage (24.825 dòng) + truy vấn Chương 4 tìm hợp đồng hiệu lực nhưng chưa từng chi trả (PJ-HN-0005/07/09/11)."),
    (23, "Mô hình chiều", "Natural key, surrogate key (159–163)", "Bắt buộc", "Surrogate INT cho mọi Dim trừ DateKey; Chương 2 bảng 3 hiện tượng mã tỉnh v1/v2 tự phát hiện."),
    (24, "Dimension", "Date dimension (179–182)", "Bắt buộc", "02_dim.sql: DimDate 4.019 dòng (2020–2030 + 19000101), thứ tiếng Việt, Tết/30-4/1-5/2-9."),
    (25, "Dimension", "NULL trong Dimension (183–189)", "Bắt buộc", "Mỗi Dim có dòng -1 'Không xác định' (DimDate: 19000101), 0 FK NULL; PayoutTierKey=-1 cho 32 dòng Cần thẩm định."),
    (26, "Dimension", "Hierarchy trong Dimension (190–197)", "Bắt buộc", "DimLocation: Điểm→Tỉnh→Vùng + ProvinceRegion; DimDate: Ngày→Tháng→Quý→Năm + YearQuarter, YearMonth."),
    (27, "Dimension", "Conformed dimension, drill-across (198–211)", "Bắt buộc", "DimDate & DimLocation dùng chung; mart.vw_ThongKeNam tổng hợp riêng WeatherYearAgg & PayoutYearAgg rồi FULL OUTER JOIN."),
    (28, "Dimension", "Degenerate dimension (212–217)", "Bắt buộc", "BatchId_DD & FileId_DD trong FactWeatherHourly; BatchId_DD & ContractNo_DD trong FactPayoutEvent."),
    (29, "Dimension", "Junk dimension (218–226)", "Bắt buộc", "DimDataFlag chỉ có 7 dòng (1 mặc định -1 + 6 tổ hợp thật sinh qua SQL SELECT DISTINCT)."),
    (30, "Dimension", "Role-playing dimension (227–232)", "Bắt buộc", "5 View vDimDate_Load, vDimDate_EventStart, vDimDate_EventEnd, vDimDate_Detected, vDimDate_Closed trên DimDate."),
    (31, "Dimension", "SCD Type 0 (236–237)", "Bắt buộc", "DimDate, DimHour, DimSource giữ cố định, không ghi đè thuộc tính lịch sử."),
    (32, "Dimension", "SCD Type 1 (238–241)", "Bắt buộc", "Sửa LocationName (DimLocation) và CustomerName (DimContract) ghi đè tại chỗ; Chương 4 minh chứng."),
    (33, "Dimension", "SCD Type 2 và quản trị (242–256)", "Bắt buộc", "DimLocation (01/07/2025 cho HN-02/03/04) & DimContract (SĐBS PJ-HN-0001/02/06/14), EffectiveDate/ExpiryDate='2100-01-01'/IsCurrent."),
    (34, "Dimension", "Kết hợp SCD Type 1 và 2 (257–259)", "Bắt buộc", "Chương 4: Bảng phân định từng cột SCD 0/1/2/3 trên DimLocation và DimContract."),
    (35, "Dimension", "SCD Type 3 (260–267)", "Bắt buộc", "Cột ProvinceCodePrev, ProvinceNamePrev trên DimLocation lưu tỉnh trước sáp nhập."),
    (36, "ETL", "Công cụ ETL; workflow; job (268–275)", "Bắt buộc", "03_pentaho/: 19 tệp .kjb/.ktr sạch (7 .kjb: J_MAIN, J_EXTRACT_AWC/DAILY/HISTORY/REF, J_DOWNLOAD_ONE_HTTP, J_LOAD_CORE; 12 .ktr)."),
    (37, "ETL", "Initial load và delta load (276–285)", "Bắt buộc", "J_EXTRACT_HISTORY (2021–2026) và J_EXTRACT_DAILY/AWC dùng etl.Watermark + cửa sổ lùi 72h/24h/7d."),
    (38, "ETL", "Không có cột delta: nạp lại rồi so sánh (286)", "Bắt buộc", "NP tải lại 7 ngày, usp_CommitWeatherBatch đối chiếu và chỉ cập nhật dòng thay đổi (RowsUpdated trong etl.BatchLog)."),
    (39, "ETL", "Load: insert/update, không xóa (287–290)", "Bắt buộc", "usp_CommitWeatherBatch dùng UPDATE + INSERT WHERE NOT EXISTS theo grain, không DELETE dữ liệu Core; chứng minh TC04–TC07."),
    (40, "ETL", "Mục tiêu biến đổi: hợp nhất, định hình (291–296)", "Bắt buộc", "Chương 5: Hợp nhất JSON (OM), XML (AWC), CSV (IEM/NP), Excel (HD), JSON (DM) về cùng °C, m/s, mm, UTC+7."),
    (41, "ETL", "Biến đổi cơ bản (297–314)", "Bắt buộc", "Khử trùng lặp, lọc giờ tương lai/cột thừa, -999/M→NULL, T→0, chuẩn hóa đơn vị & viết tắt, sinh surrogate key, etl.RejectLog."),
    (42, "ETL", "Biến đổi nâng cao (315–322)", "Bắt buộc", "Lookup Dim theo ngày hiệu lực, tách DateKey/HourKey, GroupBy ngày, tính RH Magnus & Haversine & tiền chi trả."),
    (43, "ETL", "Thứ tự xử lý: Dim trước, Fact sau (325–330)", "Bắt buộc", "J_LOAD_CORE chạy T_LOAD_DIM_LOCATION → T_LOAD_DIM_CONTRACT → OM/AWC/IEM/NP → usp_CommitWeatherBatch."),
    (44, "ETL", "Lập lịch (341–343)", "Bắt buộc", "setup_scheduler.ps1 + 2 Task Scheduler: PJICO_DWH_AWC_Hourly (phút 10 mỗi giờ) và PJICO_DWH_MAIN_Daily (05:00 hằng ngày)."),
    (45, "ETL", "Chọn công cụ ETL (344–350)", "Câu hỏi báo cáo", "Chương 10 – Câu 4: Bảng chấm điểm có trọng số Pentaho PDI vs Microsoft SSIS vs Talend cho PJICO."),
    (46, "ETL", "ETL và ELT (351–359)", "Câu hỏi báo cáo", "Chương 10 – Câu 5: Chỉ rõ phần nào là ETL (PDI biến đổi trước nạp) và phần nào là ELT (usp_CommitWeatherBatch & 8 mart.vw_*)."),
    (47, "Hiệu năng", "Index B-tree, bitmap & nguyên tắc chọn (365–378, 393)", "Bắt buộc", "02_sql/06_index.sql: UX_* trên khóa grain (gồm UX_FactPayoutEvent_ContractNoGrain), UX_*_Current filtered, IX_FactWeatherHourly_* B-tree."),
    (48, "Hiệu năng", "CSDL lưu theo cột (390–392)", "Bắt buộc", "NCCI_FactWeatherHourly trên 11 cột; Chương 7 benchmark giảm 1.430 ms → 364 ms (nhanh 3,93×)."),
    (49, "Hiệu năng", "Xử lý song song MPP (384–389)", "Câu hỏi báo cáo", "Chương 10 – Câu 6: Đánh giá quy mô PJICO hiện tại (620k dòng) vs ngưỡng dữ liệu/bộ cảm biến cần chuyển sang MPP."),
    (50, "Hiệu năng", "Cloud và on-premises (379–383)", "Câu hỏi báo cáo", "Chương 10 – Câu 7: Khuyến nghị Hybrid/On-prem + Cloud cho PJICO xét chi phí, Nghị định 53/2022/NĐ-CP & khả năng mở rộng."),
]


def build_html():
    img1 = b64_img("01_tongquan_boithuong.png")
    img2 = b64_img("02_mualon_nangnong.png")
    img3 = b64_img("03_dinhphi.png")
    img4 = b64_img("04_giamsat_dulieu.png")
    img5 = b64_img("05_pivottable_olap.png")

    matrix_html = "\n".join(
        f"<tr><td class='c'><b>{i}</b></td><td>{html.escape(grp)}</td><td>{html.escape(kc)}</td>"
        f"<td class='c'><span class='badge {('b-req' if lvl=='Bắt buộc' else 'b-opt' if 'Nâng cao' in lvl else 'b-q')}'>{html.escape(lvl)}</span></td>"
        f"<td>{html.escape(ev)}</td></tr>"
        for i, grp, kc, lvl, ev in MATRIX_ROWS
    )

    return f"""<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8"/>
<title>Báo cáo cuối kỳ IS237 — Kho dữ liệu thời tiết PJICO (Nhóm HN)</title>
<style>
  @page {{ size: A4; margin: 13mm 13mm 14mm 13mm; }}
  * {{ box-sizing: border-box; }}
  body {{ font-family: "Segoe UI", Arial, sans-serif; font-size: 9.4pt; line-height: 1.42; color: #1e293b; margin: 0; }}
  h1 {{ font-size: 16pt; color: #0f2c59; margin: 0 0 6px; }}
  h2 {{ font-size: 12pt; color: #0f2c59; border-bottom: 2px solid #1d4ed8; padding-bottom: 3px; margin: 16px 0 8px; page-break-after: avoid; }}
  h3 {{ font-size: 10pt; color: #1e3a8a; margin: 10px 0 5px; page-break-after: avoid; }}
  p {{ margin: 5px 0; text-align: justify; }}
  ul, ol {{ margin: 4px 0 8px 18px; padding: 0; }}
  li {{ margin-bottom: 3px; }}
  code {{ font-family: Consolas, monospace; font-size: 8.4pt; background: #f1f5f9; padding: 1px 4px; border-radius: 3px; color: #0f172a; }}
  table {{ width: 100%; border-collapse: collapse; margin: 7px 0 10px; font-size: 8.5pt; page-break-inside: auto; }}
  th, td {{ border: 1px solid #cbd5e1; padding: 4px 6px; vertical-align: top; }}
  th {{ background: #0f2c59; color: #ffffff; font-weight: 600; text-align: left; }}
  tr:nth-child(even) td {{ background: #f8fafc; }}
  .c {{ text-align: center; }}
  .r {{ text-align: right; }}
  .cover-box {{ background: linear-gradient(135deg, #0f2c59 0%, #1d4ed8 100%); color: #fff; padding: 16px 18px; border-radius: 6px; margin-bottom: 10px; }}
  .cover-box .sub {{ font-size: 9.5pt; opacity: .92; margin-top: 4px; }}
  .kpi-grid {{ display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; margin: 10px 0; }}
  .kpi {{ border: 1px solid #bfdbfe; background: #eff6ff; border-radius: 5px; padding: 8px; text-align: center; }}
  .kpi .val {{ font-size: 13pt; font-weight: 700; color: #1e3a8a; }}
  .kpi .lbl {{ font-size: 8pt; color: #475569; }}
  .note-box {{ background: #fefce8; border-left: 4px solid #eab308; padding: 7px 10px; margin: 8px 0; font-size: 8.8pt; }}
  .img-wrap {{ text-align: center; margin: 8px 0 10px; page-break-inside: avoid; }}
  .img-wrap img {{ max-width: 100%; max-height: 235mm; border: 1px solid #cbd5e1; border-radius: 4px; }}
  .cap {{ font-size: 8.3pt; color: #475569; font-style: italic; margin-top: 3px; }}
  .pb {{ page-break-before: always; }}
  .badge {{ display: inline-block; padding: 1px 5px; border-radius: 3px; font-size: 7.5pt; font-weight: 600; }}
  .b-req {{ background: #dbeafe; color: #1e40af; }}
  .b-opt {{ background: #dcfce7; color: #166534; }}
  .b-q {{ background: #fef3c7; color: #92400e; }}
</style>
</head>
<body>

<!-- PAGE 1: COVER & OVERVIEW -->
<div class="cover-box">
  <div style="font-size:9pt;letter-spacing:0.6px;opacity:.9;">HỌC PHẦN IS237 — KHO DỮ LIỆU (DATA WAREHOUSE)</div>
  <h1 style="color:#fff;margin-top:4px;">XÂY DỰNG KHO DỮ LIỆU THỜI TIẾT PHỤC VỤ BẢO HIỂM CHỈ SỐ PJICO</h1>
  <div class="sub">Đề tài thực hành cuối kỳ · Nhóm thực hiện: <b>Nhom_HN</b> (Cụm 4 điểm quan trắc miền Bắc neo sân bay Nội Bài <code>VVNB</code> — theo phạm vi mở giảng viên cho phép)</div>
</div>

<table>
  <tr><th style="width:26%;">Hạng mục</th><th>Thông tin thực hiện thực tế</th></tr>
  <tr><td><b>Cơ sở dữ liệu Core</b></td><td>SQL Server Express (<code>localhost\\SQLEXPRESS</code>) — Database <code>PJICO_DWH</code> (schemas: <code>core</code>, <code>etl</code>, <code>mart</code>)</td></tr>
  <tr><td><b>Công cụ ETL</b></td><td>Pentaho Data Integration 9.4 CE (<code>pdi-ce-9.4.0.0-343</code>) trên JDK 17 + JDBC Driver (Windows Integrated Auth)</td></tr>
  <tr><td><b>Giai đoạn dữ liệu thật</b></td><td>01/01/2021 – 02/12/2026 (<b>621.964</b> dòng theo giờ, <b>25.944</b> dòng theo ngày)</td></tr>
  <tr><td><b>4 điểm quan trắc</b></td><td><code>HN-01</code> Hà Nội (Hoàn Kiếm), <code>HN-02</code> Bắc Ninh, <code>HN-03</code> Vĩnh Yên, <code>HN-04</code> Hải Dương</td></tr>
  <tr><td><b>Dashboard &amp; OLAP</b></td><td>Excel kết nối trực tiếp OLEDB (<code>MSOLEDBSQL</code>) chỉ đọc từ 8 View <code>mart.vw_*</code> + Native PivotTable &amp; 3 Slicers</td></tr>
  <tr><td><b>Điểm cộng (+5đ)</b></td><td>Factless Fact <code>core.FactContractCoverage</code> (24.825 dòng) phân tích hợp đồng còn hiệu lực nhưng chưa phát sinh chi trả</td></tr>
</table>

<div class="kpi-grid">
  <div class="kpi"><div class="val">621.964</div><div class="lbl">Dòng FactWeatherHourly</div></div>
  <div class="kpi"><div class="val">25.944</div><div class="lbl">Dòng FactWeatherDaily</div></div>
  <div class="kpi"><div class="val">48 chi / 32 TĐ</div><div class="lbl">Sự kiện FactPayoutEvent (80 dòng)</div></div>
  <div class="kpi"><div class="val">1.796.000.000 đ</div><div class="lbl">Tổng chi trả giả lập (2021–2026)</div></div>
</div>

<div class="note-box">
  <b>Tuyên bố nguồn dữ liệu &amp; bản quyền:</b> Dữ liệu thời tiết trong kho là dữ liệu quan trắc và tái phân tích thật giai đoạn 01/01/2021–02/12/2026 từ:
  (1) <b>Open-Meteo</b> (<code>api.open-meteo.com</code> &amp; <code>archive-api.open-meteo.com</code> — ghi nguồn theo giấy phép mở <b>CC BY 4.0</b>);
  (2) <b>AviationWeather.gov (AWC)</b> METAR XML API &amp; <b>Iowa Environmental Mesonet (IEM)</b> ASOS METAR CSV;
  (3) <b>NASA POWER API</b> (vệ tinh MERRA-2 theo giờ);
  (4) <b>provinces.open-api.vn</b> (danh mục hành chính v1 trước 01/07/2025 và v2 từ 01/07/2025).
  Toàn bộ hợp đồng (<code>hopdong_HN.xlsx</code>), khách hàng và số tiền chi trả PJICO là <b>dữ liệu GIẢ LẬP</b> phục vụ mục đích học tập IS237.
</div>

<h3>Mục lục báo cáo</h3>
<ol>
  <li><b>Chương 1:</b> Kịch bản nghiệp vụ PJICO &amp; Phân công 4 điểm quan trắc (<code>HN-01</code>–<code>HN-04</code>)</li>
  <li><b>Chương 2:</b> Làm sạch, chuẩn hóa &amp; 3 hiện tượng mã tỉnh từ <code>provinces.open-api.vn</code></li>
  <li><b>Chương 3:</b> Kiến trúc 3 tầng, OLTP vs OLAP, Staging tệp vs Staging bảng &amp; vai trò ODS</li>
  <li><b>Chương 4:</b> Thiết kế Core Star Schema (4 bước thiết kế Fact, Additivity, NULL, SCD 0/1/2/3, Factless Fact)</li>
  <li><b>Chương 5:</b> Thiết kế ETL① (Staging) &amp; ETL② (Core) — 5 nhóm Job Pentaho, Task Scheduler &amp; 10 loại biến đổi</li>
  <li><b>Chương 6:</b> Cơ chế 5 lớp chống nạp trùng &amp; Kết quả kiểm thử 11 kịch bản TC01–TC11</li>
  <li><b>Chương 7:</b> Hiệu năng Index &amp; Nonclustered Columnstore Index (đo thực tế trước/sau)</li>
  <li><b>Chương 8:</b> Data Mart (8 View), Dashboard Excel + PivotTable &amp; Đối chiếu tính tay sự kiện chi trả</li>
  <li><b>Chương 9:</b> Bảng đối chiếu đủ 50/50 dòng Ma trận học phần IS237</li>
  <li><b>Chương 10:</b> Trả lời chi tiết 7 câu hỏi lý luận gắn với bài toán PJICO</li>
</ol>

<!-- CHAPTER 1 & 2 -->
<div class="pb"></div>
<h2>Chương 1. Kịch bản nghiệp vụ &amp; Phân công địa điểm</h2>
<p>Tổng Công ty Cổ phần Bảo hiểm Petrolimex (<b>PJICO — tình huống giả định</b>) triển khai thí điểm hai sản phẩm bảo hiểm chỉ số thời tiết chi trả tự động không cần giám định hiện trường: <code>MUA</code> (mưa rất to) và <code>NANG</code> (đợt nắng nóng gay gắt). Kho dữ liệu phục vụ 4 nhóm người dùng: <b>Phòng Bồi thường</b> (trước 8h sáng hằng ngày), <b>Phòng Pháp chế</b> (đối soát nguồn khi có khiếu nại), <b>Phòng Định phí</b> (thống kê 5 năm và bất thường tháng), và <b>Bộ phận Dữ liệu</b> (giám sát độ đầy đủ 24h, độ trễ và log ETL).</p>

<h3>1.1. Quy tắc nghiệp vụ chuẩn hóa</h3>
<ul>
  <li><b>Khung ngày Việt Nam:</b> Tính theo <code>UTC+7</code> (00:00–23:59). Ngày có <code>&lt; 20 giờ</code> có số liệu không tính <code>Tmax</code>, <code>Tmin</code> và tổng mưa ngày.</li>
  <li><b>Sản phẩm MUA:</b> Lượng mưa xác nhận = <code>MIN(MuaOM_mm, MuaNP_mm)</code>. Chỉ kích hoạt khi cả hai nguồn cùng vượt <code>100 mm</code> (100 &lt; R &le; 150 mm: <b>20%</b>; 150 &lt; R &le; 200 mm: <b>40%</b>; R &gt; 200 mm: <b>70%</b>). Nếu chỉ 1 nguồn vượt 100 mm thì xếp <i>Cần thẩm định</i> (chi 0 đ).</li>
  <li><b>Sản phẩm NANG:</b> Đợt nắng nóng gay gắt là chuỗi &ge; 3 ngày liên tiếp có <code>Tmax &ge; 37 °C</code> (3–4 ngày: <b>10%</b>; 5–6 ngày: <b>25%</b>; từ 7 ngày: <b>50%</b>). Nguồn <code>Tmax</code> ưu tiên <code>METAR</code> nếu điểm cách sân bay &le; 50 km và có số liệu; ngược lại dùng <code>OM</code>. Mỗi đợt chỉ chi trả 1 lần theo độ dài cuối cùng và STBH hiệu lực tại ngày bắt đầu sự kiện; tổng chi 1 hợp đồng trong năm không vượt 100% STBH.</li>
</ul>

<h3>1.2. Phân công 4 điểm quan trắc &amp; Khoảng cách Haversine tới sân bay VVNB</h3>
<p>Theo cho phép tự chọn cụm điểm thực tế của giảng viên, nhóm <b>Nhom_HN</b> chọn 4 điểm vùng Đồng bằng sông Hồng neo sân bay Nội Bài (<code>VVNB</code>: <code>21.2180°N, 105.8050°E</code>), gồm 3 điểm &le; 50 km và 1 điểm &gt; 50 km (<code>HN-04</code> Hải Dương) để kiểm thử quy tắc fallback Open-Meteo.</p>
<table>
  <tr><th>Mã điểm</th><th>Tên điểm</th><th>Tọa độ (Lat, Long)</th><th>Tỉnh thô (<code>locations.csv</code>)</th><th>Khoảng cách VVNB</th><th>Đại diện METAR?</th><th>Mục đích kiểm thử</th></tr>
  <tr><td class="c"><b>HN-01</b></td><td>Hà Nội (Hoàn Kiếm)</td><td>21.0285, 105.8542</td><td><code>HN</code></td><td>21,68 km (&le; 50 km)</td><td>Có (1) &rarr; METAR</td><td>Thử viết tắt <code>HN</code>, khớp dữ liệu mẫu GV-01</td></tr>
  <tr><td class="c"><b>HN-02</b></td><td>Bắc Ninh</td><td>21.1860, 106.0760</td><td><code>Bắc Ninh</code></td><td>28,32 km (&le; 50 km)</td><td>Có (1) &rarr; METAR</td><td>Đổi mã 27 &rarr; 24 &amp; nâng lên TP. Bắc Ninh</td></tr>
  <tr><td class="c"><b>HN-03</b></td><td>Vĩnh Yên</td><td>21.3100, 105.5970</td><td><code>Vĩnh Phúc</code></td><td>23,86 km (&le; 50 km)</td><td>Có (1) &rarr; METAR</td><td>Tỉnh cũ Vĩnh Phúc (26) sáp nhập vào Phú Thọ (25)</td></tr>
  <tr><td class="c"><b>HN-04</b></td><td>Hải Dương</td><td>20.9400, 106.3310</td><td><code>T. Hải Dương</code></td><td>62,72 km (&gt; 50 km)</td><td>Không (0) &rarr; OM</td><td>Kiểm thử fallback <code>OM</code> (&gt; 50 km); bỏ tiền tố <code>T.</code>; 30 &rarr; 31</td></tr>
</table>

<h2>Chương 2. Làm giàu &amp; làm sạch danh mục tỉnh thành</h2>
<p>Job <code>J_EXTRACT_REF.kjb</code> tải định kỳ từ API <code>provinces.open-api.vn</code> về <code>C:\\staging\\danhmuc\\</code>: danh mục <code>v1</code> (63 tỉnh trước 01/07/2025), <code>v2</code> (34 tỉnh từ 01/07/2025), tệp <code>depth=3</code> và tệp <code>from-legacy</code> cho 5 phường/xã đại diện của từng tỉnh v1. Cả <code>T_GEN_EXTRACT_TASKS.ktr</code> và <code>T_GEN_LEGACY_WARD_TASKS.ktr</code> đều đọc động danh sách tỉnh từ <code>_config/locations.csv</code> + <code>province_abbrev.csv</code> + <code>dm_v1</code>, tuyệt đối không viết cứng mã tỉnh.</p>
<ul>
  <li><b>Làm sạch tên tỉnh thô:</b> Đọc từ điển viết tắt cấu hình ngoài tại <code>C:\\staging\\_config\\province_abbrev.csv</code> (<code>HN &rarr; ha_noi</code>, <code>BR-VT &rarr; ba_ria_vung_tau</code>, <code>KG &rarr; kien_giang</code>, <code>TT Huế &rarr; hue</code>...), chuẩn hóa chữ thường, bỏ dấu, đổi <code>đ &rarr; d</code>, bỏ tiền tố <code>T. / Tỉnh / TP. / Thành phố</code> và so khớp <code>codename</code> v1. Nếu điểm không khớp được ghi vào <code>etl.RejectLog</code> và gán mã <code>-1</code> (<i>Chưa xác định</i>).</li>
  <li><b>Tự kiểm tra danh mục:</b> Xác nhận <code>v1 = 63</code> dòng, <code>v2 = 34</code> dòng, mã không trùng, tên không rỗng; 5 phường/xã đại diện mỗi tỉnh cũ đều quy tụ về cùng duy nhất một <code>province_code</code> mới.</li>
</ul>

<table>
  <tr><th colspan="3">Hiện tượng 1 &amp; 3: Cùng mã số nhưng đổi tỉnh / đổi loại đơn vị</th><th colspan="3">Hiện tượng 2: Cùng tên tỉnh nhưng đổi mã số</th></tr>
  <tr><th>Mã số</th><th>v1 (trước 01/07/2025)</th><th>v2 (từ 01/07/2025)</th><th>Tên tỉnh</th><th>Mã v1</th><th>Mã v2</th></tr>
  <tr><td class="c">15</td><td>Tỉnh Yên Bái (tỉnh)</td><td>Tỉnh Lào Cai (tỉnh)</td><td>An Giang</td><td class="c">89</td><td class="c">91</td></tr>
  <tr><td class="c">22</td><td>Tỉnh Quảng Ninh (tỉnh)</td><td><b>Thành phố Quảng Ninh</b> (TP TW)</td><td>Bắc Ninh</td><td class="c">27 (Tỉnh)</td><td class="c">24 (TP TW)</td></tr>
  <tr><td class="c">24</td><td>Tỉnh Bắc Giang (tỉnh)</td><td><b>Thành phố Bắc Ninh</b> (TP TW)</td><td>Gia Lai</td><td class="c">64</td><td class="c">52</td></tr>
  <tr><td class="c">44</td><td>Tỉnh Quảng Bình (tỉnh)</td><td>Tỉnh Quảng Trị (tỉnh)</td><td>Lào Cai</td><td class="c">10</td><td class="c">15</td></tr>
  <tr><td class="c">75</td><td>Tỉnh Đồng Nai (tỉnh)</td><td><b>Thành phố Đồng Nai</b> (TP TW)</td><td>Quảng Trị</td><td class="c">45</td><td class="c">44</td></tr>
  <tr><td class="c">80 / 82 / 91</td><td>Long An / Tiền Giang / Kiên Giang</td><td>Tây Ninh / Đồng Tháp / An Giang</td><td>Tây Ninh / Đồng Tháp</td><td class="c">72 / 87</td><td class="c">80 / 82</td></tr>
</table>

<!-- CHAPTER 3 -->
<div class="pb"></div>
<h2>Chương 3. Kiến trúc 3 tầng &amp; Tổng quan Data Warehouse</h2>
<div style="text-align:center;margin:8px 0;">
<svg width="100%" viewBox="0 0 820 205" xmlns="http://www.w3.org/2000/svg" style="font-family:'Segoe UI',Arial,sans-serif;">
  <defs><marker id="arr" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse"><path d="M 0 1 L 10 5 L 0 9 z" fill="#1e40af"/></marker></defs>
  <rect x="6" y="15" width="165" height="175" rx="8" fill="#eff6ff" stroke="#2563eb" stroke-width="1.5"/>
  <text x="88" y="34" text-anchor="middle" font-size="10.5" font-weight="700" fill="#1e3a8a">NGUỒN DỮ LIỆU (5)</text>
  <text x="16" y="56" font-size="9" fill="#1e293b">• Open-Meteo (JSON, 1h)</text>
  <text x="16" y="78" font-size="9" fill="#1e293b">• AWC &amp; IEM METAR (XML/CSV)</text>
  <text x="16" y="100" font-size="9" fill="#1e293b">• NASA POWER (CSV, 1h)</text>
  <text x="16" y="122" font-size="9" fill="#1e293b">• Hợp đồng PJICO (Excel)</text>
  <text x="16" y="144" font-size="9" fill="#1e293b">• provinces.open-api.vn</text>
  <text x="16" y="172" font-size="8.2" fill="#475569">Config: _config/*.csv</text>

  <line x1="171" y1="102" x2="212" y2="102" stroke="#1e40af" stroke-width="2" marker-end="url(#arr)"/>
  <text x="191" y="94" text-anchor="middle" font-size="8.5" font-weight="700" fill="#1e40af">ETL①</text>

  <rect x="216" y="15" width="170" height="175" rx="8" fill="#fefce8" stroke="#ca8a04" stroke-width="1.5"/>
  <text x="301" y="34" text-anchor="middle" font-size="10.5" font-weight="700" fill="#854d0e">TẦNG 1: STAGING TỆP</text>
  <text x="226" y="56" font-size="9" fill="#1e293b">C:\\staging\\{{nguồn}}\\inbox\\</text>
  <text x="226" y="76" font-size="8.6" fill="#475569">Persistent File Staging:</text>
  <text x="226" y="94" font-size="8.4" fill="#475569">processed\\yyyyMMdd\\, dup\\, err\\</text>
  <line x1="226" y1="108" x2="376" y2="108" stroke="#fde047"/>
  <text x="226" y="126" font-size="9" font-weight="700" fill="#854d0e">Lớp 1 &amp; Audit (schema etl):</text>
  <text x="226" y="144" font-size="8.5" fill="#1e293b">FileLog (SHA-1 + Channel)</text>
  <text x="226" y="162" font-size="8.5" fill="#1e293b">BatchLog · Watermark · RejectLog</text>
  <text x="226" y="179" font-size="8.2" fill="#475569">Đệm tạm: etl.Stg* theo BatchId</text>

  <line x1="386" y1="102" x2="427" y2="102" stroke="#1e40af" stroke-width="2" marker-end="url(#arr)"/>
  <text x="406" y="94" text-anchor="middle" font-size="8.5" font-weight="700" fill="#1e40af">ETL②</text>

  <rect x="431" y="15" width="185" height="175" rx="8" fill="#f0fdf4" stroke="#16a34a" stroke-width="1.5"/>
  <text x="523" y="34" text-anchor="middle" font-size="10.5" font-weight="700" fill="#166534">TẦNG 2: CORE (PJICO_DWH)</text>
  <text x="441" y="56" font-size="9" font-weight="700" fill="#166534">7 Dimension (Star Schema):</text>
  <text x="441" y="74" font-size="8.5" fill="#1e293b">Date (+5 vDim), Hour, Location,</text>
  <text x="441" y="90" font-size="8.5" fill="#1e293b">Source, DataFlag, Contract, PayoutTier</text>
  <line x1="441" y1="102" x2="606" y2="102" stroke="#bbf7d0"/>
  <text x="441" y="120" font-size="9" font-weight="700" fill="#166534">4 Fact (3 chính + 1 điểm cộng):</text>
  <text x="441" y="138" font-size="8.5" fill="#1e293b">FactWeatherHourly (NCCI)</text>
  <text x="441" y="154" font-size="8.5" fill="#1e293b">FactWeatherDaily · FactPayoutEvent</text>
  <text x="441" y="170" font-size="8.5" fill="#1e293b">FactContractCoverage (+5đ)</text>
  <text x="441" y="184" font-size="8" fill="#475569">Atomic SP: usp_CommitWeatherBatch</text>

  <line x1="616" y1="102" x2="654" y2="102" stroke="#1e40af" stroke-width="2" marker-end="url(#arr)"/>
  <text x="635" y="94" text-anchor="middle" font-size="8.5" font-weight="700" fill="#1e40af">ELT</text>

  <rect x="658" y="15" width="156" height="175" rx="8" fill="#eef2ff" stroke="#4f46e5" stroke-width="1.5"/>
  <text x="736" y="34" text-anchor="middle" font-size="10.5" font-weight="700" fill="#3730a3">TẦNG 3: MART &amp; BI</text>
  <text x="668" y="56" font-size="9" font-weight="700" fill="#3730a3">8 View mart.vw_*:</text>
  <text x="668" y="74" font-size="8.5" fill="#1e293b">ChiTra · MuaLon · DotNangNong</text>
  <text x="668" y="90" font-size="8.5" fill="#1e293b">SoSanhNguon · ThongKeNam</text>
  <text x="668" y="106" font-size="8.5" fill="#1e293b">BatThuongThang · ChatLuong</text>
  <text x="668" y="122" font-size="8.5" fill="#1e293b">ThoiTietHienTai (vai trò ODS)</text>
  <line x1="668" y1="134" x2="804" y2="134" stroke="#c7d2fe"/>
  <text x="668" y="152" font-size="9" font-weight="700" fill="#3730a3">Excel Dashboard Live:</text>
  <text x="668" y="168" font-size="8.5" fill="#1e293b">MSOLEDBSQL đọc mart.*</text>
  <text x="668" y="183" font-size="8.5" fill="#1e293b">PivotTable &amp; 3 Slicers</text>
</svg>
</div>

<h3>3.1. So sánh OLTP vs OLAP &amp; 5 Mục tiêu DWH (Dòng 1–2)</h3>
<table>
  <tr><th>Tiêu chí</th><th>OLTP (Hệ thống hợp đồng &amp; API thời tiết)</th><th>OLAP (<code>PJICO_DWH</code> Core &amp; Mart)</th></tr>
  <tr><td><b>Mục đích</b></td><td>Ghi nhận hợp đồng (<code>hopdong_HN.xlsx</code>), phát hành bản tin thời tiết từng thời điểm</td><td>Phân tích 6 năm thời tiết, xét kích hoạt bồi thường, định phí, đối soát khiếu nại</td></tr>
  <tr><td><b>Mô hình</b></td><td>Chuẩn hóa theo giao dịch / cấu trúc thô (JSON, XML, CSV)</td><td>Star Schema (4 Fact, 7 Dim), phi chuẩn hóa có kiểm soát</td></tr>
  <tr><td><b>Thao tác</b></td><td>Tải tệp nhỏ, tra từng hợp đồng hiện hành</td><td>Quét 620k+ dòng theo cột (NCCI), Window Function, Gaps-and-Islands, Drill-across</td></tr>
  <tr><td><b>Lịch sử</b></td><td>Cửa sổ ngắn (AWC chỉ giữ ~15 ngày)</td><td>Lưu trữ 2021–2026 + SCD Type 2/3 lưu mọi biến động hợp đồng và sáp nhập tỉnh</td></tr>
</table>

<table>
  <tr><th>5 Mục tiêu DWH (Slide tr. 16)</th><th>Minh chứng thực tế của Nhom_HN</th></tr>
  <tr><td>1. Thông tin nhất quán (Single Point of Truth)</td><td>1 CSDL Core <code>PJICO_DWH</code> hợp nhất 3 nguồn (°C, m/s, mm, UTC+7) và quy tắc <code>DimPayoutTier</code>.</td></tr>
  <tr><td>2. Truy vấn hiệu năng cao</td><td>4 Unique grain index, Filtered Unique SCD2, 3 B-tree và <code>NCCI_FactWeatherHourly</code> tăng tốc 3,93×.</td></tr>
  <tr><td>3. Dễ hiểu với người dùng cuối</td><td>8 View <code>mart.vw_*</code> đặt tên cột tiếng Việt + Dashboard Excel &amp; PivotTable trực quan.</td></tr>
  <tr><td>4. Nạp nhất quán &amp; lặp lại được</td><td>5 lớp chống trùng (FileHash, Grain dedup, Update/Insert, Watermark, Batch Transaction) kiểm chứng qua TC01–TC11.</td></tr>
  <tr><td>5. Phục vụ ra quyết định (BI)</td><td>Dashboard Excel live &amp; PivotTable trả lời đầy đủ 4 nhóm câu hỏi của 4 phòng ban.</td></tr>
</table>

<h3>3.2. Persistent File Staging vs Staging bảng (Dòng 5) &amp; <code>vw_ThoiTietHienTai</code> vs ODS thật (Dòng 12)</h3>
<p><b>Staging tệp bền vững vs Staging bảng:</b> Theo đề bài, tầng Staging là hệ thống thư mục tại <code>C:\\staging\\</code> lưu nguyên bản tệp gốc (<code>inbox\\</code> &rarr; <code>processed\\yyyyMMdd\\</code>, <code>duplicate\\</code>, <code>error\\</code>), thay cho thao tác <i>truncate after each run</i> của staging bảng tạm trong slide để phục vụ truy vết pháp lý từ <code>FactWeatherHourly.FileId_DD &rarr; etl.FileLog</code>. Ngoài ra, để tối ưu phép nối và giao dịch nguyên tử trên SQL Server, ETL② nạp vào các bảng đệm theo <code>BatchId</code> (<code>etl.StgWeatherHourly</code>, <code>etl.StgLocation</code>, <code>etl.StgContract</code>) và chỉ dọn <code>DELETE WHERE BatchId = @BatchId</code> ngay sau khi commit thành công vào Core.</p>
<p><b><code>mart.vw_ThoiTietHienTai</code> vs ODS thật:</b> View này đóng vai trò tương đương ODS khi trả về trạng thái mới nhất của từng cặp điểm &times; nguồn. Khác biệt là ODS thật là một CSDL vật lý độc lập, đồng bộ gần thời gian thực từ OLTP và hỗ trợ đọc-ghi tác nghiệp, còn <code>vw_ThoiTietHienTai</code> là View chỉ đọc đặt trên Core sau chu kỳ ETL theo giờ (AWC) và theo ngày (OM/NP).</p>

<!-- CHAPTER 4 -->
<div class="pb"></div>
<h2>Chương 4. Thiết kế mô hình Core dạng Star</h2>
<h3>4.1. Quy trình 4 bước thiết kế cho 4 bảng Fact (Dòng 21)</h3>
<table>
  <tr><th>Bảng Fact (Loại)</th><th>Bước 1: Quy trình nghiệp vụ</th><th>Bước 2: Grain (Độ hạt)</th><th>Bước 3: Các Dimension</th><th>Bước 4: Độ đo &amp; Degenerate</th></tr>
  <tr><td><b>FactWeatherHourly</b><br/>(Periodic snapshot giờ)</td><td>Thu thập số liệu khí tượng theo giờ từ 3 nguồn độc lập</td><td>1 giờ VN &times; 1 điểm &times; 1 nguồn (<code>DateKey, HourKey, LocationKey, SourceKey</code>)</td><td><code>DimDate</code>, <code>vDimDate_Load</code>, <code>DimHour</code>, <code>DimLocation</code>, <code>DimSource</code>, <code>DimDataFlag</code></td><td><code>Temperature_C</code>, <code>Dewpoint_C</code>, <code>Humidity_Pct</code>, <code>Precip_mm</code>, <code>WindSpeed_ms</code>; DD: <code>BatchId_DD</code>, <code>FileId_DD</code></td></tr>
  <tr><td><b>FactWeatherDaily</b><br/>(Periodic snapshot ngày)</td><td>Tổng hợp chất lượng ngày (&ge; 20 giờ đo) phục vụ xét kích hoạt</td><td>1 ngày VN &times; 1 điểm &times; 1 nguồn (<code>DateKey, LocationKey, SourceKey</code>)</td><td><code>DimDate</code>, <code>DimLocation</code>, <code>DimSource</code></td><td><code>Tmax_C</code>, <code>Tmin_C</code>, <code>Tavg_C</code>, <code>Precip_mm</code>, <code>HoursObserved</code></td></tr>
  <tr><td><b>FactPayoutEvent</b><br/>(Accumulating snapshot)</td><td>Phát hiện, theo dõi tiến trình đợt nắng nóng &amp; chốt chi trả</td><td>1 sự kiện &times; 1 hợp đồng (<code>ContractNo_DD, EventType, EventStartDateKey</code>)</td><td>4 role-playing <code>vDimDate_*</code> (Start, End, Detected, Closed), <code>DimContract</code>, <code>DimLocation</code>, <code>DimPayoutTier</code></td><td><code>EventDays</code>, <code>ConfirmedRain_mm</code>, <code>MaxTemp_C</code>, <code>PayoutRate</code>, <code>PayoutAmount_VND</code>; DD: <code>ContractNo_DD</code>, <code>BatchId_DD</code></td></tr>
  <tr><td><b>FactContractCoverage</b><br/>(Factless fact +5đ)</td><td>Ghi nhận phạm vi bảo hiểm hiệu lực hằng ngày của từng hợp đồng</td><td>1 ngày hiệu lực &times; 1 hợp đồng &times; 1 điểm (<code>DateKey, ContractKey, LocationKey</code>)</td><td><code>DimDate</code>, <code>DimContract</code>, <code>DimLocation</code></td><td>Không có độ đo (factless); đếm ngày phủ bảo hiểm &amp; lọc hợp đồng 0 chi trả</td></tr>
</table>

<h3>4.2. Phân loại tính cộng dồn (Additivity — Dòng 15) &amp; Chính sách NULL (Dòng 16, 25)</h3>
<table>
  <tr><th>Độ đo / Thuộc tính</th><th>Bảng</th><th>Phân loại</th><th>Quy tắc tổng hợp hợp lệ</th></tr>
  <tr><td><code>PayoutAmount_VND</code></td><td><code>FactPayoutEvent</code></td><td><b>Additive</b></td><td>Cộng được theo mọi chiều (Thời gian, Điểm, Sản phẩm, Hợp đồng) bằng <code>SUM()</code>.</td></tr>
  <tr><td><code>Precip_mm</code></td><td><code>FactWeather*</code></td><td><b>Semi-additive</b></td><td>Cộng được theo thời gian trên <b>cùng một nguồn và cùng một điểm</b>; tuyệt đối KHÔNG cộng giữa các nguồn (OM + NP) hoặc cộng gộp 4 điểm khác nhau.</td></tr>
  <tr><td><code>HoursObserved, EventDays</code></td><td><code>Daily / Payout</code></td><td><b>Semi-additive</b></td><td>Cộng qua các ngày/sự kiện tách biệt; không cộng qua nhiều nguồn của cùng 1 ngày.</td></tr>
  <tr><td><code>SumInsured_VND</code></td><td><code>DimContract</code></td><td><b>Semi-additive</b></td><td>Cộng ngang qua các hợp đồng hiệu lực tại cùng 1 thời điểm (<code>IsCurrent=1</code>); không cộng dọc theo thời gian.</td></tr>
  <tr><td><code>Temperature_C, Dewpoint_C, Humidity_Pct, WindSpeed_ms, Tmax/Tmin/Tavg, PayoutRate</code></td><td><code>Weather* / Payout</code></td><td><b>Non-additive</b></td><td>Chỉ số cường độ/tỷ lệ không cộng được; chỉ dùng <code>AVG, MIN, MAX</code>.</td></tr>
</table>

<p><b>NULL trong Fact (Dòng 16):</b> Giá trị thiếu (<code>-999</code> ở NP, <code>M</code> ở IEM, không đo mưa ở METAR) được lưu là <code>NULL</code>. Thực đo trên <b>621.964 dòng</b> của <code>core.FactWeatherHourly</code>: <code>METAR</code> (207.148 dòng, 8 NULL): <code>AVG = 24,9622 °C</code> vs thay 0 = <code>24,9612 °C</code>; <code>NP</code> (207.456 dòng, 96 NULL): <code>AVG = 23,7905 °C</code> vs thay 0 = <code>23,7795 °C</code> (lệch <code>0,0110 °C</code>); <code>OM</code> (207.360 dòng, 0 NULL): <code>24,3129 °C</code>.</p>
<p><b>NULL trong Dimension (Dòng 25):</b> Mọi FK trong Fact đều khai báo <code>NOT NULL</code>, mỗi Dim có dòng mặc định <code>-1</code> (<code>DimDate</code> dùng <code>19000101</code>). Trên dữ liệu thật, <code>FactWeatherHourly</code> &amp; <code>FactWeatherDaily</code> có 0 dòng FK = -1; riêng <code>FactPayoutEvent</code> dùng chủ đích <code>PayoutTierKey = -1</code> cho 32 sự kiện <i>Cần thẩm định</i> và <code>ClosedDateKey = 19000101</code> cho sự kiện chưa đóng.</p>

<h3>4.3. Vì sao không Snowflake (Dòng 14), Quản trị SCD 0/1/2/3 (Dòng 31–35) &amp; Factless Fact (+5đ)</h3>
<p><b>Không Snowflake <code>DimLocation</code>:</b> Giữ phẳng <code>Điểm &rarr; Tỉnh &rarr; Vùng</code> trên 9 dòng (1 dòng <code>-1</code> + 4 điểm &times; 2 phiên bản v1/v2) giúp giảm 2–3 phép JOIN khi phân tích 621k+ dòng thời tiết và đơn giản hóa việc tra cứu lịch sử trước/sau sáp nhập 01/07/2025.</p>
<table>
  <tr><th>Bảng Dim</th><th>SCD Type 0</th><th>SCD Type 1</th><th>SCD Type 2</th><th>SCD Type 3</th></tr>
  <tr><td><code>DimDate, DimHour, DimSource</code></td><td>Toàn bộ cột</td><td>—</td><td>—</td><td>—</td></tr>
  <tr><td><code>DimLocation</code></td><td><code>LocationCode, Lat, Long, StationIcao</code></td><td><code>LocationName</code>, khoảng cách</td><td><code>ProvinceCode, ProvinceName, DivisionType, CatalogVersion, EffectiveDate, ExpiryDate, IsCurrent</code></td><td><code>ProvinceCodePrev, ProvinceNamePrev</code></td></tr>
  <tr><td><code>DimContract</code></td><td><code>ContractNo, LocationCode, ProductCode</code></td><td><code>CustomerName</code></td><td><code>SumInsured_VND, PolicyStartDate, PolicyEndDate, EffectiveDate, ExpiryDate, IsCurrent</code></td><td>—</td></tr>
</table>
<p><b>Junk Dimension (<code>DimDataFlag</code> — Dòng 29):</b> Từ 3&times;3&times;3 = 27 tổ hợp lý thuyết, bảng chỉ sinh đúng <b>7 dòng</b> có thật trong dữ liệu (1 dòng <code>-1</code> + 6 tổ hợp thực tế). <b>Factless Fact <code>FactContractCoverage</code> (Dòng 22, +5đ):</b> Lưu 24.825 dòng (<code>DateKey &times; ContractKey &times; LocationKey</code>), cho phép tìm ngay các hợp đồng đóng phí đầy đủ nhưng chưa từng chi trả (như <code>PJ-HN-0005</code>: 2.162 ngày, <code>PJ-HN-0007</code>: 1.677 ngày, <code>PJ-HN-0009</code>: 2.162 ngày, <code>PJ-HN-0011</code>: 1.067 ngày — 0 đ chi trả).</p>

<!-- CHAPTER 5 -->
<div class="pb"></div>
<h2>Chương 5. Thiết kế ETL① (Staging) &amp; ETL② (Core)</h2>
<p>Thư mục <code>03_pentaho/</code> gồm <b>19 tệp</b> (7 <code>.kjb</code>, 12 <code>.ktr</code>) cấu hình qua <code>kettle.properties.sample</code> (biến <code>DWH_JDBC_URL</code>, <code>STAGING_DIR</code>, <code>GROUP_CODE</code> — Windows Integrated Auth, không chứa mật khẩu). Luồng chạy chính <code>J_MAIN.kjb</code> điều phối tuần tự: <code>J_EXTRACT_REF &rarr; J_EXTRACT_AWC &rarr; J_EXTRACT_DAILY &rarr; J_LOAD_CORE</code>.</p>
<table>
  <tr><th>Job Pentaho</th><th>Chức năng chính</th><th>Lịch chạy (Task Scheduler)</th><th>Kỹ thuật chống lỗi &amp; cấu hình</th></tr>
  <tr><td><code>J_EXTRACT_AWC.kjb</code></td><td>Tải METAR XML (tối thiểu 24h, tự mở rộng theo Watermark tới 360h)</td><td><code>PJICO_DWH_AWC_Hourly</code> — phút 10 mỗi giờ</td><td>Step HTTP chuẩn, kiểm tra XML <code>&lt;response</code>; lỗi đẩy vào <code>error\\</code></td></tr>
  <tr><td><code>J_EXTRACT_DAILY.kjb</code></td><td>Tải OM (lùi 72h) &amp; NP (lùi 7 ngày) cho 4 điểm</td><td>Trong <code>PJICO_DWH_MAIN_Daily</code> — 05:00 hằng ngày</td><td>Đọc động từ <code>locations.csv</code>; nghỉ <b>1 giây</b> (<code>DELAY</code>) sau mỗi request</td></tr>
  <tr><td><code>J_EXTRACT_HISTORY.kjb</code></td><td>Nạp lịch sử từ 01/01/2021 chia theo năm (OM archive, IEM, NP)</td><td>Chạy tay lần đầu (2021–2026)</td><td>Tải độc lập từng tác vụ, 1 nguồn lỗi không dừng nguồn khác</td></tr>
  <tr><td><code>J_EXTRACT_REF.kjb</code></td><td>Tải danh mục <code>v1</code>, <code>v2</code>, <code>depth=3</code> (động theo <code>locations.csv</code>) &amp; 5 phường <code>from-legacy</code></td><td>Hằng tháng hoặc khi có tệp mới</td><td>Chuỗi 3 bước <code>REF &rarr; REF_DEPTH3 &rarr; LEGACY_WARD</code>, không hardcode mã tỉnh</td></tr>
  <tr><td><code>J_MAIN.kjb</code></td><td>Chạy tuần tự <code>REF &rarr; AWC &rarr; DAILY &rarr; J_LOAD_CORE</code></td><td><code>PJICO_DWH_MAIN_Daily</code> — 05:00 hằng ngày</td><td>Chạy qua <code>run_kitchen.bat</code> hỗ trợ đường dẫn Unicode (<code>ShortPath</code>)</td></tr>
</table>

<h3>5.1. Quy tắc chuyển đổi trường &amp; 10 loại biến đổi bắt buộc</h3>
<ul>
  <li><b>OM (JSON):</b> Ghép mảng song song <code>time[i]</code>, cộng 7h UTC&rarr;VN, giữ <code>°C/%/mm</code>, <code>wind_speed_10m / 3,6</code> (km/h &rarr; m/s).</li>
  <li><b>AWC (XML):</b> Quy về mốc giờ UTC tròn (ưu tiên phút 00 &gt; phút 30, ưu tiên bản <code>COR</code> theo thứ tự xuất hiện <code>awcRowSeq</code>); tính RH theo công thức Magnus: <code>100·exp(17.625·Td/(243.04+Td)) / exp(17.625·T/(243.04+T))</code>; <code>wind_speed_kt × 0,514444</code>.</li>
  <li><b>IEM (CSV):</b> Chung <code>SourceKey = 2</code> (METAR); <code>(°F &minus; 32) × 5/9</code>; <code>M &rarr; NULL</code>; <code>T &rarr; 0</code>; <code>sknt × 0,514444</code>.</li>
  <li><b>NP (CSV):</b> Ghép <code>YEAR, MO, DY, HR</code> cộng 7h; <code>-999 &rarr; NULL</code>.</li>
  <li><b>10 loại biến đổi:</b> Khử trùng lặp, Lọc dòng (bỏ giờ tương lai), Lọc cột (bỏ <code>altim_in_hg, sky_condition, visibility_statute_mi, phone_code</code>), Làm sạch &amp; ánh xạ, Chuẩn hóa đơn vị/múi giờ, Sinh khóa thay thế, Nối (lookup theo khoảng hiệu lực), Tách (<code>DateKey, HourKey</code>), Gộp (Hourly &rarr; Daily khi &ge; 20 giờ), Suy diễn (RH Magnus, Haversine, chi trả). Thứ tự: Dim trước &rarr; Fact sau.</li>
</ul>

<!-- CHAPTER 6 -->
<h2>Chương 6. Cơ chế 5 lớp chống nạp trùng &amp; Kiểm thử (TC01–TC11)</h2>
<table>
  <tr><th>Lớp bảo vệ</th><th>Cơ chế cài đặt trong <code>PJICO_DWH</code></th><th>Tình huống chặn được</th></tr>
  <tr><td><b>1. Tệp (File)</b></td><td>Tính SHA-1 ở <code>T_VALIDATE_AND_LOG_FILE.ktr</code>; Filtered Unique Index <code>UQ_etl_FileLog_Hash (SourceCode, FileHash) WHERE Status IN ('NEW','LOADED')</code>. Tệp trùng chuyển sang <code>duplicate\\</code>.</td><td>Nạp lại tệp cũ hoặc chép đổi tên vào <code>inbox\\</code> (TC02).</td></tr>
  <tr><td><b>2. Dòng trong lô</b></td><td><code>ROW_NUMBER()</code> khử trùng theo grain <code>(SourceCode, LocationCode, DateKey, HourKey)</code>; ưu tiên METAR phút 00 &gt; 30, <code>COR &gt; Gốc</code>, <code>FileId DESC</code>, <code>RowOrder DESC</code>.</td><td>Nhiều tệp chồng lấn, 2 bản tin METAR/giờ, nhiều bản <code>COR</code> (TC03, TC06).</td></tr>
  <tr><td><b>3. Core Fact</b></td><td><code>usp_CommitWeatherBatch</code> &amp; <code>usp_RecalculatePayouts</code> dùng <code>UPDATE + INSERT WHERE NOT EXISTS</code>: không ghi đè NULL; Lịch sử bỏ qua giờ đã có Định kỳ; bản <code>Gốc</code> không ghi đè <code>COR</code>; FactPayoutEvent khớp theo <code>ContractNo_DD</code>. Lưới an toàn: Unique Index trên grain của 3 Fact.</td><td>Dữ liệu về muộn (TC04), <code>-999</code> đến sau (TC05), lịch sử chồng định kỳ (TC07), SĐBS hợp đồng (TC09), chạy lại đợt nắng (TC10).</td></tr>
  <tr><td><b>4. Mốc nước</b></td><td><code>etl.Watermark</code> chỉ cập nhật <code>LastDataUtc</code> tới giờ mới nhất có giá trị khác <code>NULL</code>; cửa sổ lùi OM 72h, AWC 24h, NP 7 ngày.</td><td>Không bỏ sót giờ <code>-999</code> của NASA POWER khi chờ dữ liệu về muộn (TC04).</td></tr>
  <tr><td><b>5. Lô &amp; Khôi phục</b></td><td><code>etl.BatchLog</code> (<code>RUNNING/SUCCESS/FAILED</code>), stored procedure chạy trong <code>BEGIN TRAN / XACT_ABORT ON</code>; <code>J_LOAD_CORE</code> thoát lỗi qua entry <code>ABORT</code>; <code>usp_StartBatch</code> tự thu hồi batch <code>RUNNING</code> mồ côi khi SQL Server mất kết nối; chỉ chuyển tệp sang <code>processed\\</code> sau commit.</td><td>Mất kết nối SQL Server giữa chừng khi đang nạp Fact (TC08).</td></tr>
</table>

<table>
  <tr><th>Mã</th><th>Kịch bản kiểm thử</th><th>Cơ chế xác minh &amp; kết quả thực tế (<code>test_evidence.txt</code> &amp; bản vá chuẩn hóa)</th></tr>
  <tr><td class="c"><b>TC01</b></td><td>Chạy lại ngay (<code>J_MAIN</code> 2 lần)</td><td>Lần 2 (Batch 32): <code>RowsRead=488, Inserted=0, Updated=0, Skipped=488</code>; 5 câu kiểm tra (gồm 4b) = 0; dấu vân tay giữ nguyên (<code>-670712848</code>).</td></tr>
  <tr><td class="c"><b>TC02</b></td><td>Tệp trùng nội dung đổi tên</td><td>Copy đổi tên <code>om_HN-01_TC02_renamed.json</code>: ghi <code>DUPLICATE</code> trong <code>etl.FileLog</code>, chuyển sang <code>duplicate\\</code>, Core không đổi.</td></tr>
  <tr><td class="c"><b>TC03</b></td><td>Cửa sổ chồng lấn</td><td>Batch 24: <code>RowsRead=1.152, Inserted=0, Skipped=1.152</code>; kiểm tra trùng grain = 0.</td></tr>
  <tr><td class="c"><b>TC04</b></td><td>Dữ liệu về muộn (NP <code>-999</code> &rarr; số liệu)</td><td>Lần đầu (Batch 25) giờ <code>2026-11-26 08:00/09:00Z</code> là <code>NULL</code>; sau khi nạp file có số liệu (Batch 26: <code>21,50°C / 20,80°C</code>), <code>RowsUpdated=2</code> và tự tính lại <code>FactWeatherDaily</code>.</td></tr>
  <tr><td class="c"><b>TC05</b></td><td>Không ghi đè bằng NULL</td><td>Nạp file NP chứa <code>-999</code> cho <code>2026-11-20 00:00/01:00Z</code> đã có <code>14,94°C / 15,15°C</code>: Batch 27 (<code>RowsUpdated=0, Skipped=2</code>), giữ nguyên giá trị cũ.</td></tr>
  <tr><td class="c"><b>TC06</b></td><td>Bản tin sửa COR</td><td>Tệp <code>awc_..._TC06_cor.xml</code> (Batch 28) chứa bản gốc <code>23°C</code> và bản <code>COR 24°C</code> (<code>2026-11-26 08:00Z</code>): giữ 1 dòng <code>24,00°C</code>, <code>ReportType = N'Sửa – COR'</code>, được khóa bảo vệ không cho bản <code>Gốc</code> đến sau ghi đè ngược.</td></tr>
  <tr><td class="c"><b>TC07</b></td><td>Lịch sử chồng lên định kỳ</td><td>Lưu <code>Channel</code> ngay trong <code>etl.FileLog</code> kết hợp nhận diện tên tệp nên ngay cả cửa sổ lịch sử &le; 45 ngày cũng không ghi đè kênh <code>Định kỳ</code> (Batch 29: <code>RowsSkipped=1</code>, giữ nguyên <code>20,00°C</code>).</td></tr>
  <tr><td class="c"><b>TC08</b></td><td>Lỗi giữa chừng &amp; khôi phục</td><td>Tắt SQL Server khi đang nạp: <code>J_LOAD_CORE</code> thoát mã khác 0 qua entry <code>ABORT</code>, file giữ ở <code>inbox\\</code>, watermark không đổi; bật SQL Server chạy lại: <code>usp_StartBatch</code> thu hồi batch cũ thành <code>FAILED</code> và nạp sạch với dấu vân tay khớp hệt trước lỗi.</td></tr>
  <tr><td class="c"><b>TC09</b></td><td>Hợp đồng SĐBS (SCD Type 2)</td><td>Nạp SĐBS <code>PJ-HN-0002</code> (200M &rarr; 250M từ <code>2026-01-01</code>, Batch 30): sinh <code>ContractKey=20</code>; <code>usp_UpsertDimContract</code> tự gọi <code>usp_RecalculatePayouts</code> cập nhật tại chỗ 3 sự kiện từ 2026 theo 250M (<code>62,5M / 25M / 25M</code>, khớp <code>ContractNo_DD</code>), giữ nguyên 7 sự kiện 2021–2024 ở <code>ContractKey=3</code> (200M), 0 dòng chi trả kép.</td></tr>
  <tr><td class="c"><b>TC10</b></td><td>Không chi trả lặp (chạy 3 lần)</td><td>Mỗi hợp đồng giữ đúng 1 dòng/đợt nắng nóng; kiểm tra #4 theo cả <code>ContractKey</code> và <code>ContractNo_DD</code> = 0 dòng trùng.</td></tr>
  <tr><td class="c"><b>TC11</b></td><td>Danh mục tỉnh thay đổi</td><td>Nạp lại danh mục v2 &amp; <code>T_LOAD_DIM_LOCATION</code>: <code>DimLocation</code> giữ đúng 9 dòng, kiểm tra #3 = 0.</td></tr>
</table>

<!-- CHAPTER 7 -->
<div class="pb"></div>
<h2>Chương 7. Hiệu năng Index &amp; Nonclustered Columnstore Index</h2>
<p>Tệp <code>02_sql/06_index.sql</code> cài đặt đầy đủ 4 nhóm index trên <code>PJICO_DWH</code>: (1) Unique Index khóa grain (<code>UX_FactWeatherHourly_Grain</code>, <code>UX_FactWeatherDaily_Grain</code>, <code>UX_FactPayoutEvent_Grain</code>, <code>UX_FactPayoutEvent_ContractNoGrain</code>); (2) Filtered Unique Index bảo vệ SCD2 (<code>UX_DimLocation_Current</code>, <code>UX_DimContract_Current</code>); (3) B-tree Index hỗ trợ lọc (<code>LoadDateKey</code>, <code>BatchId_DD</code>, <code>ObservationUtc</code>); và (4) <code>NCCI_FactWeatherHourly</code> trên 11 cột khóa và độ đo.</p>
<table>
  <tr><th>Phương án thực thi (620.234 dòng lúc đo <code>benchmark_columnstore.txt</code>)</th><th>Logical Reads</th><th>CPU Time</th><th>Elapsed Time</th><th>Cơ chế Execution Plan (<code>benchmark_columnstore.txt</code>)</th></tr>
  <tr><td>Rowstore (<code>OPTION (IGNORE_NONCLUSTERED_COLUMNSTORE_INDEX)</code>)</td><td>7.333 pages</td><td>1.031 ms</td><td>1.430 ms</td><td>Đọc toàn bộ hàng, Hash Aggregate kèm spill ra tempdb (Workfile 856 reads)</td></tr>
  <tr><td><b>Có Columnstore (<code>NCCI_FactWeatherHourly</code>)</b></td><td><b>4.946 pages (−32,6%)</b></td><td><b>359 ms (−65,2%)</b></td><td><b>364 ms (3,93×)</b></td><td>Columnstore Index Scan + Batch Mode execution, chỉ đọc đúng các segment cột truy vấn</td></tr>
</table>

<!-- CHAPTER 8: DATA MART & DASHBOARD -->
<h2>Chương 8. Data Mart (8 View), Dashboard Excel &amp; Đối chiếu tính tay</h2>
<table>
  <tr><th>View <code>mart.vw_*</code></th><th>Phòng ban</th><th>Grain kết quả</th><th>Kỹ thuật SQL nổi bật (không dùng <code>SELECT *</code>)</th></tr>
  <tr><td><code>vw_ChiTra</code></td><td>Bồi thường</td><td>1 sự kiện &times; 1 hợp đồng</td><td><code>SUM() OVER (PARTITION BY ContractNo_DD, YearNumber)</code> tính lũy kế YTD; kèm cột hiệu lực SCD2 hợp đồng.</td></tr>
  <tr><td><code>vw_MuaLon</code></td><td>Pháp chế</td><td>1 ngày &times; 1 điểm</td><td>Xoay mưa <code>OM</code>, <code>NP</code> thành cột; phân loại <i>Kích hoạt / Cần thẩm định / Không kích hoạt</i>.</td></tr>
  <tr><td><code>vw_DotNangNong</code></td><td>Bồi thường, Định phí</td><td>1 đợt &ge; 3 ngày &times; điểm</td><td>Gaps-and-Islands bằng <code>DATEADD(DAY, -ROW_NUMBER(), Ngay)</code>; chọn <code>METAR</code> (&le; 50 km) hoặc <code>OM</code>.</td></tr>
  <tr><td><code>vw_SoSanhNguon</code></td><td>Pháp chế</td><td>1 ngày &times; 1 giờ &times; 1 điểm</td><td>Tính biên độ lệch MAX&minus;MIN 3 nguồn, cờ <code>VuotNguong3Do</code>, JOIN <code>etl.FileLog</code> truy vết tệp gốc.</td></tr>
  <tr><td><code>vw_ThongKeNam</code></td><td>Định phí</td><td>1 năm &times; 1 điểm</td><td>Drill-across chuẩn: tổng hợp riêng <code>WeatherYearAgg</code> và <code>PayoutYearAgg</code> qua Dim dùng chung rồi mới <code>FULL OUTER JOIN</code>.</td></tr>
  <tr><td><code>vw_BatThuongThang</code></td><td>Định phí</td><td>1 tháng (đủ ngày) &times; năm &times; điểm</td><td><code>ROWS BETWEEN 5 PRECEDING AND 1 PRECEDING</code> tính baseline 5 năm; tự loại tháng chưa đủ số ngày (Th12/2026).</td></tr>
  <tr><td><code>vw_ChatLuongDuLieu</code></td><td>Dữ liệu</td><td>1 ngày &times; 1 điểm &times; 1 nguồn</td><td>Đếm <code>COUNT(Temperature_C)/24</code>, tính độ trễ từ giờ có giá trị khác <code>NULL</code> (không tính giờ <code>-999</code> của NP) &amp; ghép <code>etl.BatchLog</code>.</td></tr>
  <tr><td><code>vw_ThoiTietHienTai</code></td><td>Giám sát (ODS)</td><td>1 điểm &times; 1 nguồn (giờ mới nhất)</td><td><code>ROW_NUMBER()</code> giảm dần theo <code>DateKey, HourKey</code> trả thời tiết hiện tại.</td></tr>
</table>

<h3>8.1. Đối chiếu tính tay sự kiện chi trả tiêu biểu (gồm sau SĐBS hợp đồng)</h3>
<table>
  <tr><th>Sự kiện (<code>HN-01</code>)</th><th>Hợp đồng &amp; Phiên bản SCD2</th><th>Dữ liệu gốc</th><th>Tính tay theo quy tắc Mục 1</th><th><code>mart.vw_ChiTra</code></th></tr>
  <tr><td>1. Bão Yagi (07/09/2024)</td><td><code>PJ-HN-0001</code> (Bản 1: STBH 200M)</td><td>OM = 114,3 mm; NP = 118,6 mm</td><td>MIN = 114,3 mm (100–150 mm &rarr; 20%) &times; 200M = <b>40.000.000 đ</b></td><td><b>40.000.000 đ</b></td></tr>
  <tr><td>2. Mưa lớn 07/10/2025 (Sau SĐBS)</td><td><code>PJ-HN-0001</code> (Bản 2 từ 15/06/2025: STBH 300M)</td><td>OM = 133,0 mm; NP &gt; 133,0 mm</td><td>MIN = 133,0 mm (20%) &times; <b>300M</b> = <b>60.000.000 đ</b></td><td><b>60.000.000 đ</b></td></tr>
  <tr><td>3. Đợt nắng 16–22/06/2021</td><td><code>PJ-HN-0002</code> (Bản 1: STBH 200M)</td><td>7 ngày METAR Tmax &ge; 37°C (đỉnh 40,0°C)</td><td>Từ 7 ngày (50%) &times; 200M = <b>100.000.000 đ</b></td><td><b>100.000.000 đ</b></td></tr>
  <tr><td>4. Mưa lệch nguồn 23/07/2024</td><td><code>PJ-HN-0001</code> (STBH 200M)</td><td>OM = 115,4 mm; NP = 7,9 mm</td><td>Chỉ 1 nguồn &gt; 100 mm &rarr; <i>Cần thẩm định</i> = <b>0 đ</b></td><td><b>0 đ (Cần thẩm định)</b></td></tr>
</table>

<div class="pb"></div>
<h3>8.2. Ảnh chụp 5 trang Dashboard Excel &amp; PivotTable OLAP</h3>
<div class="img-wrap"><img src="{img1}"/><div class="cap">Hình 8.1. Trang 01_TongQuan_BoiThuong — Lọc Điểm/Năm, 4 KPI động, chi trả theo năm &times; sản phẩm và bảng đối chiếu sự kiện.</div></div>
<div class="img-wrap"><img src="{img2}"/><div class="cap">Hình 8.2. Trang 02_MuaLon_NangNong — Thống kê đối soát mưa (2.162 ngày/điểm, 8.648 tổng), biểu đồ phân tán OM vs NP và danh sách đợt nắng nóng.</div></div>
<div class="pb"></div>
<div class="img-wrap"><img src="{img3}"/><div class="cap">Hình 8.3. Trang 03_DinhPhi — Thống kê theo năm (Drill-across) &amp; bất thường từng tháng đủ số liệu năm 2026 (Tháng 8 = +228,6 mm).</div></div>
<div class="img-wrap"><img src="{img4}"/><div class="cap">Hình 8.4. Trang 04_GiamSatDuLieu — Độ lệch 3 nguồn 14 ngày, độ đầy đủ 24h, độ trễ và thời tiết hiện tại (ODS).</div></div>
<div class="pb"></div>
<div class="img-wrap"><img src="{img5}"/><div class="cap">Hình 8.5. Trang 05_PivotTable_OLAP — Excel PivotTable kết nối mart.vw_MuaLon &amp; mart.vw_ChiTra, kèm 3 Slicers và Drill-down Năm &rarr; Tháng &rarr; Ngày.</div></div>

<!-- CHAPTER 9: 50/50 MATRIX -->
<div class="pb"></div>
<h2>Chương 9. Bảng đối chiếu Ma trận học phần IS237 (50/50 dòng)</h2>
<table>
  <tr><th style="width:4%;">#</th><th style="width:13%;">Nhóm</th><th style="width:24%;">Khái niệm (trang PDF slide)</th><th style="width:12%;">Mức</th><th>Minh chứng cụ thể trong thư mục nộp <code>Nhom_HN\\</code></th></tr>
  {matrix_html}
</table>

<!-- CHAPTER 10: 7 ESSAY QUESTIONS -->
<div class="pb"></div>
<h2>Chương 10. Trả lời 7 câu hỏi lý luận gắn với bài toán PJICO</h2>

<h3>Câu 1 (Dòng 4): Thư mục <code>C:\\staging</code> có phải là Data Lake không? Vì sao?</h3>
<p><b>Không.</b> Dù <code>C:\\staging</code> lưu tệp thô nguyên bản (JSON, XML, CSV, XLSX) trong <code>processed\\yyyyMMdd\\</code>, nó chỉ là <b>Persistent File Staging</b> chứ chưa phải Data Lake vì 4 lý do kỹ thuật: (1) Lưu trên NTFS cục bộ một máy, thiếu lưu trữ đối tượng phân tán/mở rộng ngang (S3/ADLS/HDFS); (2) Không có lớp Schema-on-Read &amp; Data Catalog (Iceberg/Delta/Hive Metastore) để Spark/Presto truy vấn trực tiếp hàng nghìn tệp thô; (3) Thiếu dữ liệu phi cấu trúc thực thụ cho R&amp;D (ảnh radar mây, ảnh giám định tổn thất, PDF hợp đồng scan); (4) Quản trị chống trùng dựa vào <code>etl.FileLog</code> trên SQL Server thay vì transaction log của định dạng Lakehouse.</p>

<h3>Câu 2 (Dòng 9): Có nên dùng CSDL In-Memory cho Core của PJICO không?</h3>
<p><b>Không nên dùng In-Memory OLTP</b> làm kiến trúc chính cho Core PJICO; thay vào đó <b>Nonclustered Columnstore Index + Buffer Pool</b> tối ưu hơn hẳn vì: (1) Core PJICO là kho OLAP đọc-nhiều, ghi theo lô (giờ/ngày), không phải hệ thống khớp lệnh giao dịch độ trễ dưới 1 ms; (2) SQL Server Express giới hạn cứng ~1.410 MB Buffer Pool (và giới hạn bộ nhớ In-Memory mỗi DB), giữ toàn bộ Fact tăng trưởng nhiều năm trong RAM dễ gây tràn bộ nhớ khi nạp lô; (3) Trên dữ liệu thật 621.964 dòng (đo kiểm chuẩn tại 620.234 dòng), <code>NCCI_FactWeatherHourly</code> chạy chỉ mất <b>364 ms</b>, dư sức đáp ứng SLA trước 8h sáng của Phòng Bồi thường.</p>

<h3>Câu 3 (Dòng 11): MOLAP, ROLAP, Tabular Model — Khi nào PJICO cần dựng Cube riêng?</h3>
<p>Kiến trúc 8 View <code>mart.vw_*</code> hiện tại là <b>ROLAP</b> thuần túy (kết hợp cache của Excel PivotTable). Ở quy mô thử nghiệm 4 điểm (~620k dòng, &lt; 0,4 giây), chưa cần dựng Cube SSAS/Tabular riêng. PJICO chỉ cần chuyển sang Tabular Model / MOLAP Cube khi đạt một trong 3 ngưỡng: (1) Mở rộng toàn quốc (3.321 xã/phường hoặc lưới 10&times;10 km, &ge; 50–100 triệu dòng/năm) làm View ROLAP mất &gt; 10–30 giây; (2) Hàng trăm đại lý/chi nhánh kéo PivotTable đồng thời cần cô lập tải khỏi Core; (3) Cần thư viện KPI định phí DAX/MDX phức tạp kèm phân quyền Row-Level Security theo chi nhánh.</p>

<h3>Câu 4 (Dòng 45): Bảng chấm điểm có trọng số chọn công cụ ETL cho PJICO</h3>
<table>
  <tr><th>Tiêu chí lựa chọn (gắn với PJICO)</th><th class="c">Trọng số</th><th class="c">Pentaho PDI (CE)</th><th class="c">Microsoft SSIS</th><th class="c">Talend Open Studio</th></tr>
  <tr><td>1. Chi phí bản quyền (thử nghiệm R&amp;D nội bộ)</td><td class="c">25%</td><td class="c">5 (1,25)</td><td class="c">3 (0,75)*</td><td class="c">3 (0,75)**</td></tr>
  <tr><td>2. Hỗ trợ đa nguồn API (REST JSON, XML, CSV lồng header, Excel)</td><td class="c">25%</td><td class="c">5 (1,25)</td><td class="c">2 (0,50)</td><td class="c">5 (1,25)</td></tr>
  <tr><td>3. Tích hợp SQL Server Express &amp; Windows Task Scheduler</td><td class="c">20%</td><td class="c">4 (0,80)</td><td class="c">5 (1,00)</td><td class="c">4 (0,80)</td></tr>
  <tr><td>4. Hỗ trợ SCD1/2, Lookup, Transaction &amp; Checksum chống trùng</td><td class="c">20%</td><td class="c">5 (1,00)</td><td class="c">4 (0,80)</td><td class="c">4 (0,80)</td></tr>
  <tr><td>5. Dễ bảo trì, nhẹ, không khóa bản quyền IDE/Runtime</td><td class="c">10%</td><td class="c">4 (0,40)</td><td class="c">4 (0,40)</td><td class="c">2 (0,20)**</td></tr>
  <tr><td><b>TỔNG ĐIỂM GIA QUYỀN</b></td><td class="c"><b>100%</b></td><td class="c"><b>4,70 / 5,0</b></td><td class="c"><b>3,45 / 5,0</b></td><td class="c"><b>3,80 / 5,0</b></td></tr>
</table>
<p style="font-size:8.2pt;color:#475569;">(*) SSIS đòi hỏi bản Standard/Enterprise để triển khai SSISDB Catalog sản xuất. (**) Talend Open Studio đã bị Qlik ngừng phát hành bản miễn phí từ 2024.</p>

<h3>Câu 5 (Dòng 46): Phần nào trong bài thực hành là ETL, phần nào mang bản chất ELT?</h3>
<p>Hệ thống áp dụng kiến trúc lai <b>ETL + ELT</b>: (1) <b>ETL thuần</b> diễn ra từ <code>C:\\staging</code> qua các transformation Pentaho (<code>T_LOAD_OM/AWC/IEM/NP</code>, <code>T_LOAD_DIM_*</code>): giải mã JSON/XML/CSV/Excel, lọc dòng/cột, chuẩn hóa <code>°F/km/h/knot &rarr; °C/m/s</code>, tính RH Magnus, đổi múi giờ <code>UTC+7</code>, tính SHA-1 và Haversine trong JVM trước khi ghi vào DB; (2) <b>ELT (Transform in-database)</b> gồm bước <code>etl.StgWeatherHourly &rarr; usp_CommitWeatherBatch / usp_RecalculatePayouts</code> (đối soát chéo giữa 3 nguồn, tổng hợp Daily, Gaps-and-Islands tìm đợt nắng nóng, áp trần 100% STBH trong T-SQL) và toàn bộ <b>8 View <code>mart.vw_*</code></b> biến đổi trực tiếp lúc truy vấn (Transform on Query).</p>

<h3>Câu 6 (Dòng 49): Khi nào PJICO cần chuyển sang kiến trúc xử lý song song MPP?</h3>
<p>Với 4 điểm &times; 6 năm (~620k dòng, &lt; 200 MB), SQL Server Express đơn nút + Columnstore xử lý trong ~0,36 giây nên chưa cần MPP. PJICO chỉ cần chuyển sang MPP (Microsoft Fabric/Synapse, Snowflake, BigQuery hoặc ClickHouse) khi dữ liệu vượt ngưỡng <b>vài tỷ dòng / nhiều Terabyte</b> (ví dụ bảo hiểm tham số toàn quốc cho hàng triệu thửa ruộng/ao nuôi dùng lưới vệ tinh 1&times;1 km tần suất 10–15 phút kết hợp ảnh viễn thám NDVI/radar) hoặc khi bài toán định phí Monte Carlo / Catastrophe Modeling chạy đêm vượt ngưỡng SLA (&gt; 2–4 giờ).</p>

<h3>Câu 7 (Dòng 50): Cloud vs On-Premises — PJICO nên đặt Kho dữ liệu ở đâu?</h3>
<p>Xét đặc thù doanh nghiệp bảo hiểm tại Việt Nam chịu điều chỉnh của Luật Kinh doanh Bảo hiểm và <b>Nghị định 53/2022/NĐ-CP</b> (lưu trữ dữ liệu người dùng tại Việt Nam), PJICO nên theo lộ trình <b>On-Premises giai đoạn thử nghiệm &rarr; Hybrid Cloud (hoặc Cloud Region tại Việt Nam)</b> khi mở rộng: giữ dữ liệu định danh khách hàng/hợp đồng (<code>DimContract</code>) tại Datacenter nội bộ để bảo vệ PII và kết nối gần hệ thống Core bảo hiểm, đồng thời đẩy dữ liệu thời tiết lưới công khai khổng lồ và tác vụ tính định phí mùa vụ lên Object Storage / Cloud Region đạt chuẩn Tier III đặt tại Việt Nam.</p>

</body>
</html>
"""


def main():
    edge = find_edge()
    html_str = build_html()
    tmp_dir = tempfile.gettempdir()
    tmp_pdf = os.path.join(tmp_dir, "pjico_baocao.pdf")
    edge_prof = os.path.join(tmp_dir, "edge_pdf_prof")
    with open(TMP_HTML, "w", encoding="utf-8") as f:
        f.write(html_str)
    if os.path.exists(tmp_pdf):
        os.remove(tmp_pdf)
    file_url = "file:///" + TMP_HTML.replace("\\", "/")
    cmd = [
        edge,
        "--headless=new",
        "--disable-gpu",
        "--no-pdf-header-footer",
        f"--user-data-dir={edge_prof}",
        f"--print-to-pdf={tmp_pdf}",
        file_url,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0 or not os.path.exists(tmp_pdf):
        raise RuntimeError(f"Edge PDF render failed: {res.stderr}")
    shutil.copy2(tmp_pdf, OUT_PDF)
    for p in (TMP_HTML, tmp_pdf):
        if os.path.exists(p):
            os.remove(p)
    print("Generated PDF:", OUT_PDF, os.path.getsize(OUT_PDF), "bytes")


if __name__ == "__main__":
    main()
