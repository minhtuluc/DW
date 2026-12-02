"""
upgrade_and_export_dashboard.py
Chay tren may demo co Microsoft Excel ban quyen + SQL Server Express (PJICO_DWH):
1. Refresh toan bo 8 ket noi OLEDB mart.vw_* (dong bo du lieu moi nhat sau khi chay ETL/kiem thu)
2. Bo sung cac bang/bieu do nang cao tren Excel (Luy ke & Trang thai, Phien ban HD SCD2,
   Lich Tmax dot nang nong, Bo loc Diem C3 + Bieu do Tmax 03_DinhPhi, Bang BatchLog &
   Do day du theo thang 04_GiamSatDuLieu, tat RowGrand tren PivotMuaLon, xep lai 3 Slicer)
3. Tinh toan lai toan bo cong thuc va xuat 5 anh PNG chat luong cao vao Nhom_HN/05_dashboard/
"""
import os
import time
import shutil
import win32com.client as win32
import pythoncom
from PIL import ImageGrab

ROOT = os.path.dirname(os.path.abspath(__file__))
DASH_DIR = os.path.join(ROOT, "Nhom_HN", "05_dashboard")
XLSX = os.path.join(DASH_DIR, "PJICO_DWH_Dashboard.xlsx")
BAK = XLSX + ".pre_upgrade.bak"


def apply_thin_borders(rng):
    for b_id in (7, 8, 9, 10, 11, 12):
        try:
            b = rng.Borders(b_id)
            b.LineStyle = 1
            b.Weight = 2
            b.Color = 0xD9D9D9
        except Exception:
            pass


def export_range_png(ws, addr, out_path):
    ws.Activate()
    ws.Application.ActiveWindow.DisplayGridlines = True
    rng = ws.Range(addr)
    for attempt in range(6):
        rng.CopyPicture(Appearance=1, Format=2)
        time.sleep(0.4 + attempt * 0.25)
        img = ImageGrab.grabclipboard()
        if img is not None:
            img.save(out_path, "PNG")
            print(f"[PNG] {os.path.basename(out_path)}: {img.size[0]}x{img.size[1]}")
            return
    raise RuntimeError(f"Could not capture clipboard PNG for {ws.Name}!{addr}")


def main():
    if not os.path.exists(XLSX):
        raise FileNotFoundError(XLSX)
    shutil.copy2(XLSX, BAK)

    pythoncom.CoInitialize()
    excel = win32.DispatchEx("Excel.Application")
    excel.Visible = True
    excel.ScreenUpdating = True
    excel.DisplayAlerts = False

    try:
        wb = excel.Workbooks.Open(XLSX)

        # Ensure Connection5 uses dynamic 14-day window
        conn5 = wb.Connections("Connection5")
        conn5.OLEDBConnection.CommandText = (
            "SELECT * FROM mart.vw_SoSanhNguon "
            "WHERE NgayVN >= DATEADD(DAY, -14, (SELECT MAX(NgayVN) FROM mart.vw_SoSanhNguon)) "
            "ORDER BY MaDiem, DateKey, GioVN"
        )

        # Refresh all live SQL Server mart.vw_* connections
        for i in range(1, wb.Connections.Count + 1):
            c = wb.Connections(i)
            try:
                c.OLEDBConnection.BackgroundQuery = False
            except Exception:
                pass
        wb.RefreshAll()
        excel.CalculateUntilAsyncQueriesDone()

        # ------------------------------------------------------------------
        # 1. Sheet 01_TongQuan_BoiThuong
        # ------------------------------------------------------------------
        ws1 = wb.Worksheets("01_TongQuan_BoiThuong")
        ws1.Range("A2").Value = (
            "Nguồn thời tiết thật: Open-Meteo (CC BY 4.0), NASA POWER, METAR (AWC/IEM) từ 01/01/2021–02/12/2026 "
            "| Hợp đồng & tiền chi trả là dữ liệu GIẢ LẬP cho học phần IS237 · Đọc 100% từ mart.*"
        )
        ws1.Columns("D").ColumnWidth = 28
        ws1.Range("L29").Copy(ws1.Range("M29"))
        ws1.Range("L29").Copy(ws1.Range("N29"))
        ws1.Range("M29").Value = "Lũy kế năm (đ)"
        ws1.Range("N29").Value = "Trạng thái"

        # Dynamically resolve target rows on Data_ChiTra after RefreshAll()
        dc = wb.Worksheets("Data_ChiTra")
        dc_vals = dc.UsedRange.Value or ()
        target_specs = [
            ("HN-01", "PJ-HN-0002", 2021, 100000000),
            ("HN-01", "PJ-HN-0001", 2024, 0),
            ("HN-01", "PJ-HN-0001", 2024, 40000000),
            ("HN-01", "PJ-HN-0001", 2025, 60000000),
            ("HN-01", "PJ-HN-0002", 2026, 62500000),
            ("HN-04", "PJ-HN-0013", 2024, 104000000),
        ]
        fallback_rows = [3, 13, 17, 19, 21, 78]
        src_rows = []
        for idx, (loc, cno, yr, amt) in enumerate(target_specs):
            found_r = None
            for r_idx, row_vals in enumerate(dc_vals, start=1):
                if r_idx == 1 or not row_vals or len(row_vals) < 21:
                    continue
                if (
                    str(row_vals[1] or "").strip() == loc
                    and str(row_vals[10] or "").strip() == cno
                    and int(float(row_vals[5] or 0)) == yr
                    and round(float(row_vals[20] or 0)) == amt
                ):
                    found_r = r_idx
                    break
            src_rows.append(found_r if found_r is not None else fallback_rows[idx])

        for idx, sr in enumerate(src_rows):
            r = 30 + idx
            if sr != fallback_rows[idx]:
                ws1.Range(f"B{r}").Formula = f"=Data_ChiTra!B{sr}"
                ws1.Range(f"C{r}").Formula = f"=Data_ChiTra!K{sr}"
                ws1.Range(f"D{r}").Formula = f"=Data_ChiTra!M{sr}"
                ws1.Range(f"E{r}").Formula = f"=Data_ChiTra!G{sr}"
                ws1.Range(f"F{r}").Formula = f"=Data_ChiTra!H{sr}"
                ws1.Range(f"G{r}").Formula = f"=Data_ChiTra!O{sr}"
                ws1.Range(f"H{r}").Formula = f'=IF(Data_ChiTra!P{sr}="","—",Data_ChiTra!P{sr})'
                ws1.Range(f"I{r}").Formula = f'=IF(Data_ChiTra!Q{sr}="","—",Data_ChiTra!Q{sr})'
                ws1.Range(f"J{r}").Formula = f"=Data_ChiTra!S{sr}"
                ws1.Range(f"K{r}").Formula = f"=Data_ChiTra!T{sr}"
                ws1.Range(f"L{r}").Formula = f"=Data_ChiTra!U{sr}"
            ws1.Range(f"L{r}").Copy(ws1.Range(f"M{r}"))
            ws1.Range(f"B{r}").Copy(ws1.Range(f"N{r}"))
            ws1.Range(f"M{r}").Formula = f"=Data_ChiTra!V{sr}"
            ws1.Range(f"M{r}").NumberFormat = "#,##0"
            ws1.Range(f"M{r}").Font.Bold = False
            ws1.Range(f"N{r}").Formula = f"=Data_ChiTra!W{sr}"
            ws1.Range(f"N{r}").Font.Bold = False
            ws1.Range(f"N{r}").HorizontalAlignment = -4108

        ws1.Columns("M").ColumnWidth = 17
        ws1.Columns("N").ColumnWidth = 16
        ch1 = ws1.ChartObjects("Chart 1")
        ch1.Left = ws1.Columns("G").Left
        ch1.Width = (ws1.Columns("N").Left + ws1.Columns("N").Width) - ws1.Columns("G").Left

        ws1.Range("B28").Copy(ws1.Range("B37"))
        ws1.Range("B37").Value = "4. HỢP ĐỒNG CÓ SỬA ĐỔI BỔ SUNG (SCD TYPE 2 — Nguồn: mart.vw_ChiTra)"
        t4_headers = [
            ("B", "Mã điểm"), ("C", "Số hợp đồng"), ("D", "Khách hàng"),
            ("E", "Sản phẩm"), ("F", "STBH trước SĐBS (đ)"), ("G", "STBH sau SĐBS (đ)"),
            ("H", "Số SK trước SĐBS"), ("I", "Số SK sau SĐBS"), ("J", "Tổng chi (VND)"),
        ]
        for col_l, title in t4_headers:
            ws1.Range("B29").Copy(ws1.Range(f"{col_l}38"))
            ws1.Range(f"{col_l}38").Value = title

        amended = [
            ("HN-01", "PJ-HN-0001", "HTX Nông nghiệp Sông Hồng", "MUA"),
            ("HN-01", "PJ-HN-0002", "Công ty Sự kiện Thủ Đô", "NANG"),
            ("HN-02", "PJ-HN-0006", "KCN Yên Phong Logistics", "NANG"),
        ]
        for idx, (loc, cno, cust, prod) in enumerate(amended):
            r = 39 + idx
            ws1.Range(f"B{r}").Value = loc
            ws1.Range(f"C{r}").Value = cno
            ws1.Range(f"D{r}").Value = cust
            ws1.Range(f"E{r}").Value = prod
            ws1.Range(f"F{r}").Formula = f"=_xlfn.MINIFS(Data_ChiTra!$T:$T,Data_ChiTra!$K:$K,C{r})"
            ws1.Range(f"G{r}").Formula = f"=_xlfn.MAXIFS(Data_ChiTra!$T:$T,Data_ChiTra!$K:$K,C{r})"
            ws1.Range(f"H{r}").Formula = f'=COUNTIFS(Data_ChiTra!$K:$K,C{r},Data_ChiTra!$T:$T,F{r},Data_ChiTra!$W:$W,"Đã chi trả")'
            ws1.Range(f"I{r}").Formula = f'=COUNTIFS(Data_ChiTra!$K:$K,C{r},Data_ChiTra!$T:$T,G{r},Data_ChiTra!$W:$W,"Đã chi trả")'
            ws1.Range(f"J{r}").Formula = f'=SUMIFS(Data_ChiTra!$U:$U,Data_ChiTra!$K:$K,C{r},Data_ChiTra!$W:$W,"Đã chi trả")'
            ws1.Range(f"B{r}:J{r}").Font.Name = "Segoe UI"
            ws1.Range(f"B{r}:J{r}").Font.Size = 10
            ws1.Range(f"B{r}:C{r}").Font.Bold = True
            ws1.Range(f"B{r}:C{r}").HorizontalAlignment = -4108
            ws1.Range(f"E{r}").HorizontalAlignment = -4108
            ws1.Range(f"F{r}:J{r}").NumberFormat = "#,##0"
            ws1.Range(f"J{r}").Font.Bold = True
            apply_thin_borders(ws1.Range(f"B{r}:J{r}"))

        ws1.Range("B42").Value = "Lưu ý: PJ-HN-0014 (HN-04, NANG) SĐBS 210M -> 280M (01/05/2025) nhưng chưa phát sinh đợt nắng nóng mới sau SĐBS."
        ws1.Range("B42").Font.Italic = True
        ws1.Range("B42").Font.Size = 9
        ws1.Range("B42").Font.Color = 0x595959

        # ------------------------------------------------------------------
        # 2. Sheet 02_MuaLon_NangNong
        # ------------------------------------------------------------------
        ws2 = wb.Worksheets("02_MuaLon_NangNong")
        for r in range(6, 10):
            ws2.Range(f"G{r}").Formula = f"=SUM(D{r}:F{r})"
            ws2.Range(f"G{r}").NumberFormat = "#,##0"

        ws2.Range("B27").Copy(ws2.Range("B40"))
        ws2.Range("B40").Value = "4. LỊCH PHÂN BỐ CÁC ĐỢT NẮNG NÓNG THEO NĂM × THÁNG (Tmax đỉnh °C — mart.vw_DotNangNong)"
        ws2.Range("B28").Copy(ws2.Range("B41"))
        ws2.Range("B41").Value = "Năm"
        for m in range(1, 13):
            col_l = chr(66 + m)
            ws2.Range("C28").Copy(ws2.Range(f"{col_l}41"))
            ws2.Range(f"{col_l}41").Value = m
            ws2.Range(f"{col_l}41").NumberFormat = '"Th."0'
            ws2.Range(f"{col_l}41").HorizontalAlignment = -4108
            if ws2.Columns(col_l).ColumnWidth < 8.5:
                ws2.Columns(col_l).ColumnWidth = 8.5

        for idx, yr in enumerate(range(2021, 2027)):
            r = 42 + idx
            ws2.Range(f"B{r}").Value = yr
            ws2.Range(f"B{r}").Font.Name = "Segoe UI"
            ws2.Range(f"B{r}").Font.Size = 10
            ws2.Range(f"B{r}").Font.Bold = True
            ws2.Range(f"B{r}").HorizontalAlignment = -4108
            for m in range(1, 13):
                col_l = chr(66 + m)
                cell = ws2.Range(f"{col_l}{r}")
                cell.Formula = (
                    f'=IF(_xlfn.MAXIFS(Data_DotNangNong!$H:$H,Data_DotNangNong!$D:$D,$B{r},'
                    f'Data_DotNangNong!$E:$E,"<="&EOMONTH(DATE($B{r},{col_l}$41,1),0),'
                    f'Data_DotNangNong!$F:$F,">="&DATE($B{r},{col_l}$41,1))=0,"—",'
                    f'_xlfn.MAXIFS(Data_DotNangNong!$H:$H,Data_DotNangNong!$D:$D,$B{r},'
                    f'Data_DotNangNong!$E:$E,"<="&EOMONTH(DATE($B{r},{col_l}$41,1),0),'
                    f'Data_DotNangNong!$F:$F,">="&DATE($B{r},{col_l}$41,1)))'
                )
                cell.Font.Name = "Segoe UI"
                cell.Font.Size = 9.5
                cell.NumberFormat = "0.0"
                cell.HorizontalAlignment = -4108
            apply_thin_borders(ws2.Range(f"B{r}:N{r}"))

        heat_rng = ws2.Range("C42:N47")
        heat_rng.FormatConditions.Delete()
        fc1 = heat_rng.FormatConditions.Add(Type=1, Operator=7, Formula1="39")
        fc1.Interior.Color = 0xA5A5FC
        fc1.Font.Bold = True
        fc2 = heat_rng.FormatConditions.Add(Type=1, Operator=7, Formula1="38")
        fc2.Interior.Color = 0xAAD7FE
        fc2.Font.Bold = True
        fc3 = heat_rng.FormatConditions.Add(Type=1, Operator=7, Formula1="37")
        fc3.Interior.Color = 0x8AF0FE

        # ------------------------------------------------------------------
        # 3. Sheet 03_DinhPhi
        # ------------------------------------------------------------------
        ws3 = wb.Worksheets("03_DinhPhi")
        ws3.Range("B3").Value = "LỌC ĐIỂM:"
        ws3.Range("B3").Font.Name = "Segoe UI"
        ws3.Range("B3").Font.Size = 10
        ws3.Range("B3").Font.Bold = True
        ws3.Range("B3").Interior.Color = 0xF2E6D9
        ws3.Range("B3").HorizontalAlignment = -4108
        ws3.Range("C3").Value = "HN-01"
        ws3.Range("C3").Font.Name = "Segoe UI"
        ws3.Range("C3").Font.Size = 10
        ws3.Range("C3").Font.Bold = True
        ws3.Range("C3").Interior.Color = 0xD9EBFC
        ws3.Range("C3").HorizontalAlignment = -4108
        apply_thin_borders(ws3.Range("B3:C3"))
        ws3.Range("C3").Validation.Delete()
        ws3.Range("C3").Validation.Add(Type=3, AlertStyle=1, Operator=1, Formula1="HN-01,HN-02,HN-03,HN-04")
        ws3.Range("D3").Value = "(Chọn mã điểm tại C3 — cập nhật toàn bộ Bảng 1, Bảng 2 và 3 biểu đồ)"
        ws3.Range("D3").Font.Name = "Segoe UI"
        ws3.Range("D3").Font.Size = 9
        ws3.Range("D3").Font.Italic = True
        ws3.Range("D3").Font.Color = 0x595959

        ws3.Range("B4").Formula = '="1. THỐNG KÊ THEO NĂM — " & $C$3 & " (mart.vw_ThongKeNam — Drill-across)"'
        for r in range(6, 12):
            for col_l, src_col in [("C","E"), ("D","F"), ("E","G"), ("F","H"), ("G","I"), ("H","J"), ("I","K")]:
                ws3.Range(f"{col_l}{r}").Formula = f"=SUMIFS(Data_ThongKeNam!${src_col}:${src_col},Data_ThongKeNam!$B:$B,$C$3,Data_ThongKeNam!$A:$A,B{r})"

        ws3.Range("B14").Formula = '="2. BẤT THƯỜNG TỪNG THÁNG NĂM 2026 SO VỚI TB 2021–2025 — " & $C$3 & " (Chỉ các tháng đủ số liệu)"'
        ws3.Range("B25:I25").Copy(ws3.Range("B26:I26"))
        ws3.Range("B26").Value = 11
        for r in range(16, 27):
            ws3.Range(f"C{r}").Formula = f"=SUMIFS(Data_BatThuongThang!$F:$F,Data_BatThuongThang!$D:$D,$C$3,Data_BatThuongThang!$B:$B,B{r})"
            ws3.Range(f"D{r}").Formula = f"=AVERAGEIFS(Data_BatThuongThang!$G:$G,Data_BatThuongThang!$D:$D,$C$3,Data_BatThuongThang!$B:$B,B{r})"
            ws3.Range(f"E{r}").Formula = f"=AVERAGEIFS(Data_BatThuongThang!$H:$H,Data_BatThuongThang!$D:$D,$C$3,Data_BatThuongThang!$B:$B,B{r})"
            ws3.Range(f"F{r}").Formula = f"=AVERAGEIFS(Data_BatThuongThang!$I:$I,Data_BatThuongThang!$D:$D,$C$3,Data_BatThuongThang!$B:$B,B{r})"
            ws3.Range(f"G{r}").Formula = f"=SUMIFS(Data_BatThuongThang!$J:$J,Data_BatThuongThang!$D:$D,$C$3,Data_BatThuongThang!$B:$B,B{r})"
            ws3.Range(f"H{r}").Formula = f"=SUMIFS(Data_BatThuongThang!$K:$K,Data_BatThuongThang!$D:$D,$C$3,Data_BatThuongThang!$B:$B,B{r})"
            ws3.Range(f"I{r}").Formula = f"=SUMIFS(Data_BatThuongThang!$L:$L,Data_BatThuongThang!$D:$D,$C$3,Data_BatThuongThang!$B:$B,B{r})"

        ws3.Range("B27:I27").ClearContents()
        ws3.Range("B27:I27").Interior.ColorIndex = -4142
        ws3.Range("B27:I27").Borders.LineStyle = 0
        ws3.Range("B27").Value = "Lưu ý: Tháng 12/2026 mới có 2/31 ngày — chưa đủ số liệu tháng theo quy tắc Mục 2 nên loại khỏi bất thường tháng."
        ws3.Range("B27").Font.Name = "Segoe UI"
        ws3.Range("B27").Font.Size = 9
        ws3.Range("B27").Font.Italic = True
        ws3.Range("B27").Font.Color = 0x595959

        ws3_ch1 = ws3.ChartObjects("Chart 1")
        ws3_ch1.Left = ws3.Columns("J").Left + 6
        ws3_ch1.Top = ws3.Rows(4).Top
        ws3_ch1.Width = 340
        ws3_ch1.Height = 155
        ws3_ch1.Chart.ChartTitle.Text = "Số ngày cực đoan theo năm"

        ws3_ch2 = ws3.ChartObjects("Chart 2")
        ws3_ch2.Left = ws3.Columns("J").Left + 6
        ws3_ch2.Top = ws3_ch1.Top + ws3_ch1.Height + 10
        ws3_ch2.Width = 340
        ws3_ch2.Height = 148
        ws3_ch2.Chart.SeriesCollection(1).XValues = ws3.Range("B16:B26")
        ws3_ch2.Chart.SeriesCollection(1).Values = ws3.Range("I16:I26")
        ws3_ch2.Chart.Axes(1).TickLabelPosition = -4134
        ws3_ch2.Chart.ChartTitle.Text = "Chênh lệch mưa 2026 vs TB 2021–2025 (mm)"

        for co in list(ws3.ChartObjects()):
            if co.Name == "Chart 3":
                co.Delete()
        ws3_ch3 = ws3.ChartObjects().Add(ws3_ch1.Left, ws3_ch2.Top + ws3_ch2.Height + 10, 340, 148)
        ws3_ch3.Name = "Chart 3"
        ch3 = ws3_ch3.Chart
        ch3.ChartType = 51
        sr3 = ch3.SeriesCollection().NewSeries()
        sr3.Name = "Lệch Tmax (°C)"
        sr3.XValues = ws3.Range("B16:B26")
        sr3.Values = ws3.Range("F16:F26")
        sr3.Format.Fill.ForeColor.RGB = 0x3C4CE7
        ch3.HasTitle = True
        ch3.ChartTitle.Text = "Chênh lệch Tmax 2026 vs TB 2021–2025 (°C)"
        ch3.ChartTitle.Font.Size = 11
        ch3.HasLegend = False
        ch3.Axes(1).TickLabelPosition = -4134

        # ------------------------------------------------------------------
        # 4. Sheet 04_GiamSatDuLieu
        # ------------------------------------------------------------------
        ws4 = wb.Worksheets("04_GiamSatDuLieu")
        for col_l, title in [("I", "Dòng đọc"), ("J", "Chèn"), ("K", "Cập nhật"), ("L", "Bỏ qua")]:
            ws4.Range("H12").Copy(ws4.Range(f"{col_l}12"))
            ws4.Range(f"{col_l}12").Value = title
            ws4.Columns(col_l).ColumnWidth = 11.5

        for r in range(13, 25):
            for dst_c, src_c in [("I", "M"), ("J", "N"), ("K", "O"), ("L", "P")]:
                ws4.Range(f"H{r}").Copy(ws4.Range(f"{dst_c}{r}"))
                ws4.Range(f"{dst_c}{r}").Formula = (
                    f"=_xlfn.MAXIFS(Data_ChatLuong!${src_c}:${src_c},"
                    f"Data_ChatLuong!$C:$C,B{r},Data_ChatLuong!$E:$E,C{r},Data_ChatLuong!$L:$L,H{r})"
                )
                ws4.Range(f"{dst_c}{r}").NumberFormat = "#,##0"

        ws4_ch1 = ws4.ChartObjects("Chart 1")
        ws4_ch1.Left = ws4.Columns("M").Left + 10
        ws4_ch1.Top = ws4.Rows(4).Top
        ws4_ch1.Width = 420
        ws4_ch1.Height = 320

        ws4.Range("B26").Copy(ws4.Range("B41"))
        ws4.Range("B41").Value = "4. ĐỘ ĐẦY ĐỦ DỮ LIỆU THEO THÁNG NĂM 2026 (%, cảnh báo < 90% — mart.vw_ChatLuongDuLieu)"
        ws4.Range("B12").Copy(ws4.Range("B42"))
        ws4.Range("B42").Value = "Mã điểm"
        ws4.Range("C12").Copy(ws4.Range("C42"))
        ws4.Range("C42").Value = "Nguồn"
        for m in range(1, 12):
            col_l = chr(67 + m)
            ws4.Range("E12").Copy(ws4.Range(f"{col_l}42"))
            ws4.Range(f"{col_l}42").Value = m
            ws4.Range(f"{col_l}42").NumberFormat = '"Th."0'
            ws4.Range(f"{col_l}42").HorizontalAlignment = -4108

        for idx in range(12):
            src_r = 13 + idx
            r = 43 + idx
            ws4.Range(f"B{src_r}").Copy(ws4.Range(f"B{r}"))
            ws4.Range(f"C{src_r}").Copy(ws4.Range(f"C{r}"))
            ws4.Range(f"B{r}").Formula = f"=B{src_r}"
            ws4.Range(f"C{r}").Formula = f"=C{src_r}"
            for m in range(1, 12):
                col_l = chr(67 + m)
                cell = ws4.Range(f"{col_l}{r}")
                cell.Formula = (
                    f"=AVERAGEIFS(Data_ChatLuong!$I:$I,Data_ChatLuong!$A:$A,2026,"
                    f"Data_ChatLuong!$B:$B,{col_l}$42,Data_ChatLuong!$C:$C,$B{r},Data_ChatLuong!$E:$E,$C{r})"
                )
                cell.Font.Name = "Segoe UI"
                cell.Font.Size = 9.5
                cell.NumberFormat = "0.0"
                cell.HorizontalAlignment = -4108
            apply_thin_borders(ws4.Range(f"B{r}:N{r}"))

        comp_rng = ws4.Range("D43:N54")
        comp_rng.FormatConditions.Delete()
        cfc = comp_rng.FormatConditions.Add(Type=1, Operator=6, Formula1="90")
        cfc.Interior.Color = 0xCACAFE
        cfc.Font.Color = 0x1B1B99
        cfc.Font.Bold = True

        # ------------------------------------------------------------------
        # 5. Sheet 05_PivotTable_OLAP
        # ------------------------------------------------------------------
        ws5 = wb.Worksheets("05_PivotTable_OLAP")
        ws5.PivotTables("PivotMuaLon_DrillDown").RowGrand = False
        if ws5.Columns("B").ColumnWidth < 14:
            ws5.Columns("B").ColumnWidth = 14

        base_left = ws5.Columns("J").Left
        s1 = ws5.Shapes("Slc_MaDiem")
        s2 = ws5.Shapes("Slc_Nam")
        s3 = ws5.Shapes("Slc_TrangThai")
        s1.Left, s1.Top, s1.Width, s1.Height = base_left, 82, 175, 166
        s2.Left, s2.Top, s2.Width, s2.Height = base_left + 185, 82, 175, 166
        s3.Left, s3.Top, s3.Width, s3.Height = base_left + 370, 82, 205, 166

        excel.CalculateFullRebuild()

        # Verify zero formula errors on all 5 presentation sheets
        err_codes = {-2146826288, -2146826281, -2146826273, -2146826265, -2146826259, -2146826252, -2146826246}
        err_strs = {"#DIV/0!", "#N/A", "#NAME?", "#NULL!", "#NUM!", "#REF!", "#VALUE!"}
        found_errors = []
        for sname in ["01_TongQuan_BoiThuong", "02_MuaLon_NangNong", "03_DinhPhi", "04_GiamSatDuLieu", "05_PivotTable_OLAP"]:
            sh = wb.Worksheets(sname)
            vals = sh.UsedRange.Value or ()
            for ri, row in enumerate(vals, start=1):
                if not isinstance(row, tuple):
                    row = (row,)
                for ci, val in enumerate(row, start=1):
                    # Columns P:R (16..18) on 02_MuaLon_NangNong use intentional NA() for XY scatter series separation
                    if sname == "02_MuaLon_NangNong" and ci in (16, 17, 18) and val == -2146826246:
                        continue
                    if (isinstance(val, int) and val in err_codes) or (isinstance(val, str) and val.strip() in err_strs):
                        found_errors.append((sname, ri, ci, val))
        if found_errors:
            raise RuntimeError(f"Excel formula errors found: {found_errors}")
        print("Formula error check: 0 errors across 5 presentation sheets.")

        wb.Save()

        export_range_png(ws1, "A1:N43", os.path.join(DASH_DIR, "01_tongquan_boithuong.png"))
        export_range_png(ws2, "A1:N48", os.path.join(DASH_DIR, "02_mualon_nangnong.png"))
        export_range_png(ws3, "A1:P38", os.path.join(DASH_DIR, "03_dinhphi.png"))
        export_range_png(ws4, "A1:S55", os.path.join(DASH_DIR, "04_giamsat_dulieu.png"))
        export_range_png(ws5, "A1:R56", os.path.join(DASH_DIR, "05_pivottable_olap.png"))

        wb.Close(SaveChanges=False)
        if os.path.exists(BAK):
            os.remove(BAK)
        print("UPGRADE & PNG EXPORT COMPLETED!")
    finally:
        excel.Quit()
        pythoncom.CoUninitialize()


if __name__ == "__main__":
    main()
