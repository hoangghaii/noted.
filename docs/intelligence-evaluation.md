# Phase 01 — đánh giá engine chủ đề

Ngày 2026-11-03. **Trạng thái: đang triển khai spike; chưa chọn engine. Đã có số đếm và số đo tài nguyên trên iPhone thật (xem [mục iPhone](#iphone-12-pro-thật-2026-11-03)); quality gate chưa đo vì chưa có nhãn.**

## Phạm vi và dữ liệu

- Build: Noted 1.0 (1), Debug, iOS Simulator 27.0, iPhone 12 Pro simulator `C66461EB-A8D0-424A-84FF-DC4A800E88B0`.
- Màn DEBUG trên simulator đếm **12 mục: 0 ảnh (0 có OCR, 0 không OCR), 0 link, 12 ghi chú; 0 nhãn**. Đây là dữ liệu thử nghiệm trên simulator, **không phải số mục của iPhone thật** và không đủ để đánh giá ảnh hay phân nhóm. [Báo cáo JSON tổng hợp](evidence/20261103-topic-phase01/simulator-report.json) ghi baseline thiếu nhãn, NL asset chưa có và Vision thiếu ảnh gán nhãn; không có precision/confusion để kết luận. Ảnh chụp UI nằm tạm tại `/private/tmp/noted-topic-label-attachments/` để tránh đưa nội dung mục vào repo.
- Màn **Dữ liệu & backup → Đánh giá AI · DEBUG → Gán nhãn chủ đề** cho phép gán một topic và các tag mong muốn trên từng mục. Số ảnh có/không OCR được tính tại chỗ. Nhãn nằm ở `Application Support/IntelligenceEvaluation/labels.json`, ngoài `NotedLibrary/library.store`; chỉ xuất JSON bằng thao tác ShareLink rõ ràng. JSON có ID, nhãn và tag mong muốn, không có nội dung mục. Chưa có nhãn thật đủ để đo; tránh xuất nếu ID/tag cũng là thông tin cá nhân cần giữ kín.
- Nút **Chạy đánh giá local** tạo `Application Support/IntelligenceEvaluation/report.json` chỉ chứa số đếm, metric, confusion theo topic/loại và thời gian; không ghi nội dung mục hay ID. Người dùng chủ động chọn xuất. Baseline tên topic, Natural Language và Vision feature-print 1-NN được đo trên calibration/holdout, gồm cả nhãn “Không rõ” làm trường hợp âm khi hiệu chỉnh ngưỡng. Báo cáo tách coverage của mục có text khỏi coverage chung; chỉ hiện precision khi candidate thực sự có dự đoán.
- `splitSeed = noted-topic-evaluation-v1` phân calibration/holdout theo ID trước khi hiệu chỉnh ngưỡng. Chưa dùng holdout để chọn ngưỡng.
- Định nghĩa Carepath do người dùng cung cấp 2026-11-03: con đường sự nghiệp, gồm định hướng công việc, cập nhật CV để có job, cơ hội giúp thăng tiến, và công cụ hỗ trợ công việc/phát triển sự nghiệp. Ví dụ người dùng nêu: công nghệ/AI tool/tip AI có thể giúp phát triển sự nghiệp; một job theo đánh giá cá nhân giúp thăng tiến. “Tìm việc” **có thể là chủ đề phụ của Carepath tùy mục**, không ép hai nhóm loại trừ nhau. Màn gán nhãn vì vậy lưu tối đa hai chủ đề phụ; gate nhóm chính vẫn tính riêng. Cần thêm mục thật do người dùng gán để đo biên chồng lấn này.

## Candidate và mức kiểm chứng

| Candidate | Có trong spike | Kiểm chứng hiện tại | Còn thiếu |
|---|---|---|---|
| Alias/từ khóa | `KeywordBaseline` chuẩn hóa dấu tiếng Việt, từ khớp nguyên token, trả unknown khi hòa | Unit test các ví dụ cà phê, tìm việc, Java lập trình, Việt/Anh | Alias của từng nhóm từ nhãn người dùng; precision/coverage trên holdout. Baseline không được gọi là AI. |
| Apple Natural Language | `ContextualEmbeddingEngine` mean-pool token, L2, chia đoạn theo ký tự, báo `engineVersion`; không tự tải asset | Compile cho iOS 17 simulator; test phát hiện candidate tiếng Việt | Kiểm tra `hasAvailableAssets`, xác minh không mất token trên OCR dài vì giới hạn ký tự chỉ là proxy, đo chất lượng và thời gian. Không dùng kết quả khi asset vắng. |
| Vision | `VNClassifyImageRequest` và `VNGenerateImageFeaturePrintRequest`, ảnh downsample tối đa 1600 px; evaluator có feature-print 1-NN và ngưỡng chọn trên calibration | Compile; fixture ảnh tổng hợp thử trên simulator nhưng Vision trả `NSOSStatusErrorDomain -1: Failed to create espresso context` | Chạy fixture trên iPhone thật, đo confusion ảnh đã gán nhãn, tỷ lệ giảm unknown ở ảnh không OCR và p95. |
| multilingual-e5-small | Recipe pin revision, SHA-256 các file lớn, MIT model card, xuất fp16/int8 weight và fixture parity | `compare_vectors.py` có 3 test; Python syntax check | Chưa tải/convert model. Tokenizer là XLM-R SentencePiece, cần implementation native và token-ID parity trước khi chạy app; cosine ≥0.99, đo tài nguyên/chất lượng sau đó. |

Apple ghi `NLContextualEmbedding.languages` có tiếng Việt từ iOS 17, nhưng khả năng có asset và chất lượng trên máy vẫn phải kiểm tra: [Apple Natural Language](https://developer.apple.com/documentation/naturallanguage/nlcontextualembedding/languages). E5 cần `query: `/`passage: ` và giới hạn tối đa 512 token theo [model card](https://huggingface.co/intfloat/multilingual-e5-small); recipe spike dùng 128 token và kiểm tra tokenizer [ở pinned revision](https://huggingface.co/intfloat/multilingual-e5-small/tree/fd1525a9fd15316a2d503bf26ab031a61d056e98).

## Kết quả chạy được ghi nhận

- Build simulator: `xcodebuild ... -destination 'platform=iOS Simulator,id=C66461EB-A8D0-424A-84FF-DC4A800E88B0' ... build` thành công. App Group cần ad hoc signing với entitlement trong bản build tạm; bản unsigned mở lên nhưng không truy cập được App Group. Bản signed cài đè và mở Thư viện, không gỡ app.
- Cả cấu hình Debug (`build-for-testing`) và Release (`build`) cho iPhone 12 Pro simulator biên dịch thành công; màn gán nhãn và evaluator chỉ có trong DEBUG. `.env` và `Config/Local.xcconfig` không đổi.
- `IntelligenceEngineTests`: 5 pass, 1 skip, 0 fail trên iPhone 12 Pro simulator. Vision được skip **chỉ khi** runtime trả lỗi Espresso `NSOSStatusErrorDomain -1` đã quan sát; không tính là Vision pass. `xcresult`: `/private/tmp/noted-topic-engine-tests-checked.xcresult`. Fixture không chứa dữ liệu cá nhân.
- Toàn bộ `NotedTests` sau sửa review: **56 pass, 1 skip Vision, 0 fail** trên cùng simulator. `xcresult`: `/private/tmp/noted-topic-final3-units.xcresult`.
- `python3 -m unittest discover -s scripts/topic-model-evaluation -p 'test_*.py'`: 3/3.
- UI test màn gán nhãn DEBUG và chạy/xuất báo cáo local: **1/1** trên simulator sau khi ký ad hoc App Group entitlement cho bản build tạm và chạy `test-without-building`. `xcresult`: `/private/tmp/noted-topic-final3-ui.xcresult`. Lần test trước với app unsigned không thể mở thư viện; không tính là pass.
- Verify lại 2026-11-03 trên simulator **mới, sạch** `iPhone 12 Pro (Topic P01 Verify)` `94FA34A3-E6CC-41A5-A46B-D7AEF98C6C71` (iOS 27.0), DerivedData riêng: `NotedTests` **57 test, 56 pass, 1 skip Vision (Espresso), 0 fail**; `IntelligenceLabelingUITests` 1/1 (scheme `Noted-DeviceGate`); Release build thành công và binary không chứa chuỗi màn gán nhãn; Python 3/3. Lưu ý: project đặt `SUPPORTED_PLATFORMS = iphoneos`, nên lệnh simulator phải có `-sdk iphonesimulator`, nếu không sẽ build ra binary máy thật và cài lên simulator thất bại.
- Môi trường hiện có Python 3.14, thiếu torch/transformers/coremltools và model E5 chưa cached. Recipe chưa chạy conversion; không có số cosine native/reference.

## iPhone 12 Pro thật (2026-11-03)

Máy `Hải - iPhone 12 Pro` (iPhone13,3), iOS 27.0.1 (24A446), Noted 1.0 (1) Debug, bundle `dev.nguyenhoanghai861.Noted`, thư viện nhập từ `.notedbackup`. Báo cáo `report.json` schema v2 lấy ra bằng `xcrun devicectl device copy from --domain-type appDataContainer`; chỉ có số đếm/số đo, không có nội dung hay ID. Không đưa file vào repo.

**Thư viện thật: 73 mục** — 27 ảnh (37%; cả 27 có OCR, 0 ảnh không OCR), 20 link (27%), 26 ghi chú (36%); 0 nhãn. Tỷ lệ khác ước lượng 50/40/10 trong plan. 73 mục < 150 nên gate nhãn (≥150, ≥10/nhóm) **không thể đạt** với thư viện hiện tại; theo plan, nhóm tự khám phá sẽ yếu và nên dựa vào topic người dùng khai báo. Chưa có ảnh không chữ nên không đo được việc Vision giảm “Chưa phân nhóm” cho loại này.

| Phép đo (gate) | Kết quả | Gate |
|---|---|---|
| NL contextual cold load, chỉ `load()` (≤3 s) | 55,6 ms | Đạt |
| NL warm p95 / mục, 50 lượt lặp trên 73 mục (≤300 ms) | 37,1 ms; batch 50 tổng 1,18 s; 0 lỗi | Đạt |
| Vision cold, ảnh đầu (tham khảo) | 175,7 / 209,2 ms (2 lượt) | — |
| Vision warm p95 / ảnh, 50 lượt lặp trên 27 ảnh (≤500 ms) | 98,6 / 106,4 ms (2 lượt), 0 lỗi | Đạt |
| Memory delta Vision (≤250 MB) | +40,6 / +38,8 MB `phys_footprint` | Đạt |
| Memory delta NL (≤250 MB) | −18,7 MB — **không tin cậy**: đo sau Vision nên lẫn bộ nhớ Vision được giải phóng; chưa đo peak | Chưa kết luận |
| Batch 50 không làm chậm thao tác lưu | Chưa đo (evaluator chạy trong màn DEBUG, không song song thao tác lưu) | Chưa đo |

- `engineVersion`: `nl-contextual-5C45D94E-BAB4-4927-94B6-8B5745C46289-r1-mean-v1`, `vision-classify-r2-feature-r2-v1`.
- Asset NL tiếng Việt tải được qua nút **Tải model Natural Language tiếng Việt** (người dùng bấm). Sau đó hai lượt chạy qua UI test (mỗi lượt cài lại app bằng `xcodebuild test`) lại báo `assets unavailable`. Chưa xác định nguyên nhân (cài lại app hay lý do khác); Phase 02 không được giả định asset luôn có và phải xử lý trạng thái vắng asset.
- Số đo tài nguyên **không** chứng minh chất lượng phân nhóm; chưa có precision/coverage/confusion vì 0 nhãn.
- Test trên máy: `IntelligenceEngineTests` 9/9 (Vision feature print pass, không skip như simulator); `IntelligenceLabelingUITests` 1/1 (scheme `Noted-DeviceGate`).

## Bộ mẫu tổng hợp trên iPhone (2026-11-03) — không phải dữ liệu người dùng

`IntelligenceSyntheticCorpus` (`synthetic-corpus-v1`, chỉ DEBUG, không ghi vào `library.store`): 175 mục do AI viết kèm nhãn do AI đặt, gồm 141 ghi chú và 34 link, không có ảnh. Mỗi nhóm có 30 mục, riêng “Không rõ” có 25. Dữ liệu trộn Việt có dấu, không dấu, tiếng Anh, kiểu OCR và có các ca khó (Java/CoffeeScript → Không rõ; bán cà phê → Kiếm thêm thu nhập; Carepath sát Tìm việc). Calibration 140 mục, holdout 35 mục, cùng `splitSeed`. Kết quả này chỉ cho biết engine có phân biệt được các chủ đề theo cách viết của bộ mẫu hay không; **không dùng để nghiệm thu gate** (`sufficientLabelsForGate = false`).

| Candidate (holdout 35) | Ngưỡng | Precision | Coverage | Ghi chú |
|---|---|---|---|---|
| Baseline tên topic (không phải AI) | — | 3/3 = 100% | 8,6% | Chỉ bắt được khi chữ trùng tên topic |
| NL contextual mean-pool | cosine ≥0,90, margin 0,02 | 8/10 = 80% | 28,6% | Dưới gate 85% / 70% |

- Confusion NL trên holdout: đúng Cà phê 3, Hài hước 3, Kiếm thêm thu nhập 2. Sai: một mục Không rõ → Carepath và một mục Không rõ → Cà phê. Toàn bộ Carepath (6) và Tìm việc (7) thành unknown; link gần như luôn unknown.
- Ngưỡng chọn được rất cao (0,90) nên vector mean-pool của NL có thể rất giống nhau giữa các chủ đề. Đây là suy luận, chưa đo phân bố cosine.
- Tài nguyên (lượt này): NL cold load 80,4 ms, warm p95 20,8 ms, batch 50 mất 0,95 s, memory +0,9 MB.
- Holdout chỉ 35 mục, mỗi nhóm 5–7 mục, nên sai số lớn. Dù vậy, **NL contextual mean-pool không đạt gate ngay cả trên dữ liệu tổng hợp tương đối sạch**. Đây là tín hiệu bất lợi cho candidate này; quyết định cuối vẫn cần nhãn thật.

## Mean-centering và E5 trên iPhone (2026-11-03) — bộ mẫu tổng hợp

Mean-centering: trừ vector trung bình của toàn bộ mục (không dùng nhãn) rồi chuẩn hóa lại, áp dụng cho mọi engine chữ. E5 `multilingual-e5-small` ở revision pin `fd1525a`, convert bằng `export.py` (Python 3.11.14, coremltools 8.3.0, torch 2.5.1, transformers 4.44.2). Model chạy trên máy qua `CoreMLEmbeddingEngine` với tokenizer native `XLMRobertaTokenizer`. File model được copy vào Application Support của bản Debug, không đóng gói vào app.

**Parity:**
- Token ID của tokenizer native khớp Python **187/187** bản ghi (175 mục tổng hợp và 12 ca biên: emoji, full-width, NFD, ligature, CJK, zero-width, chuỗi 300 ký tự, chuỗi rỗng).
- Vector trên iPhone so với PyTorch: fp16 cosine 0,99989–1,0004; int8 0,99984–1,0002. Ngưỡng yêu cầu ≥0,99.
- Compute units: int8 với `.all`/`.cpuAndGPU` bị `LLVM ERROR: out of memory`; `.cpuOnly` cho vector NaN; chỉ `.cpuAndNeuralEngine` đạt parity.

**Chất lượng** (holdout 35 mục, **dữ liệu tổng hợp, không dùng để nghiệm thu**):

| Candidate | Ngưỡng / margin | Precision | Coverage |
|---|---|---|---|
| Baseline tên topic (không phải AI) | — | 100% (3/3) | 8,6% |
| NL contextual | 0,90 / 0,02 | 80% (8/10) | 28,6% |
| NL contextual mean-centered | 0,35 / 0,06 | 85,7% (12/14) | 40% |
| E5 fp16 hoặc int8, vector gốc | 0 / 0,02 | 100% (1/1) | 2,9% |
| **E5 fp16 hoặc int8, mean-centered** | 0,10 / 0,04 | **83,3% (25/30)** | **85,7%** |

- E5 fp16 và int8 cho kết quả giống hệt nhau trên holdout này.
- Lỗi của E5 mean-centered: cả 3 mục “Không rõ” trong holdout bị gán vào chủ đề (Cà phê 2, Carepath 1); 2 mục Tìm việc thành Carepath. Ngoài ra Hài hước 2, Kiếm thêm thu nhập 2 và Tìm việc 1 trả về unknown.
- E5 dạng vector gốc gần như không dự đoán, vì cosine giữa các mục đều cao. Mean-centering là bước bắt buộc với E5.

**Tài nguyên E5 trên iPhone:**
- Cold load (parse tokenizer 16 MB + load model): int8 735 ms, fp16 755 ms. **Đã đính chính 2026-11-04:** đây là lần load sau NL và sau model kia trong cùng process, không phải cold load thật. Xem [mục đo riêng](#gate-tài-nguyên-e5-đo-riêng-2026-11-04).
- Warm p95: int8 3,1 ms/mục, fp16 3,4 ms/mục; batch 50 mục int8 mất 146 ms. Gate ≤300 ms.
- Memory delta khoảng +16,7 MB. Không tin cậy vì đo sau NL và chưa đo peak.
- Dung lượng `.mlmodelc`: int8 113 MB, fp16 224 MB, cộng tokenizer 16 MB.

**Kết luận tạm (2026-11-03, đã thay bằng mục dưới):** E5 int8 mean-centered là candidate tốt nhất. Coverage vượt gate và precision sát 85%, nhưng chỉ trên dữ liệu tổng hợp với holdout 35 mục. Chưa chọn engine: cần nhãn thật để đo precision/confusion, cần đo thêm memory peak và ảnh hưởng tới thao tác lưu.

## Gate tài nguyên E5, đo riêng (2026-11-04)

Đo trên iPhone 12 Pro, iOS 27.0.1, bản Debug, `.cpuAndNeuralEngine`, theo hai cách:
- **Test `testE5IsolatedResourceGateOnDevice`** (opt-in `TEST_RUNNER_NOTED_E5_RESOURCE=1`, chạy một mình nên process sạch và chỉ có E5). App lưu 30 ghi chú khi rảnh, rồi lưu 30 ghi chú trên main actor trong lúc một task nền embed liên tục các batch 50 mục của bộ tổng hợp. Peak lấy từ `ledger_phys_footprint_peak`. Mỗi lần `xcodebuild test` cài lại app.
- **Probe khi mở app** (`--e5-load-probe <variant>`, chỉ có trong DEBUG): mỗi lần app khởi động thì load E5 một lần và ghi thêm một dòng vào `IntelligenceEvaluation/e5-load-probe.jsonl`. Cài app một lần, rồi mở lại nhiều lần bằng `devicectl device process launch --terminate-existing`, không cài lại. Delta memory của probe có lẫn phần app khởi động.

| | int8 | fp16 | Gate |
|---|---|---|---|
| Load lần đầu sau khi cài (test, 4 lần chạy) | 25,7–31,1 s | 14,5 s | ≤3 s ✗ |
| Load lần đầu sau khi cài (probe) | 22,9 s | 14,5 s | ≤3 s ✗ |
| Load ở các lần mở app sau (probe, 2 lần mỗi model) | 2,23–2,25 s | 2,24–2,29 s | ≤3 s ✓ (sát) |
| Instance thứ hai trong cùng process (test) | 2,37 s | 2,13 s | — |
| Memory sau load / sau các batch (test) | +224 / +225–293 MB | +39 / +96 MB | ≤250 MB |
| Peak tăng, lần đầu sau khi cài (test) | **+591 MB** | +97 MB | ≤250 MB |
| Peak tăng, các lần mở sau (probe) | +104 MB | +104 MB | ≤250 MB ✓ |
| Warm p95 mỗi mục (test) | 4,3–8,9 ms | 4,6 ms | ≤300 ms ✓ |
| Một batch 50 mục (test) | 159–266 ms | 181–225 ms | — |
| Lưu ghi chú p95, khi rảnh → trong lúc batch chạy | 8,9–15,0 → 11,2–21,7 ms | 8,8 → 11,2 ms | không chậm ✓ |

**Nhận xét:**
- Lần load đầu sau khi cài hoặc cập nhật app chậm, vì Core ML specialize model cho Neural Engine. Bản đã specialize được cache và vẫn còn sau khi tắt và mở lại app. Mỗi lần cài lại thì mất cache. Lần trả phí đầu này vi phạm gate cold load, nên model phải được load trong task nền, không chặn UI hay thao tác lưu, và các mục đó tạm ở trạng thái “Chưa phân nhóm” cho tới khi model sẵn sàng.
- int8 nhỏ hơn trên đĩa (113 MB so với 224 MB) nhưng tốn RAM hơn: lần đầu peak +591 MB, vượt gate. Sau khi load thì giữ khoảng +225 MB, khác với fp16 chỉ +39 MB. Có thể Neural Engine giải nén weight int8 ra bộ nhớ (chưa kiểm chứng). Trên bộ tổng hợp, chất lượng của hai bản giống hệt nhau.
- Lưu ghi chú trong lúc batch chạy chậm thêm khoảng 2–3 ms ở median, p95 dưới 22 ms. Người dùng không nhận ra được độ chậm này.

**Kết luận tài nguyên:** chọn **E5 fp16** (`e5-small-fd1525a-fp16-t128-mean-v1`), không chọn int8. Với fp16, các gate p95, memory, batch/lưu và cold load khi đã có cache đều đạt. Gate cold load không đạt ở lần đầu sau khi cài hoặc cập nhật (14,5 s); điều này chấp nhận được nếu load chạy nền như mô tả ở trên. App tăng khoảng 240 MB (model 224 MB và tokenizer 16 MB) nếu đóng gói model. Quyết định engine cuối cùng vẫn chờ chất lượng trên nhãn thật.

## Nhãn thật trên iPhone (2026-11-04)

Người dùng gán nhãn 75 mục (28 ảnh đều có OCR, 21 link, 26 ghi chú), bằng màn DEBUG, rồi chạy đánh giá local. Asset NL tiếng Việt đã được tải lại trước khi chạy. Chưa ai gán tag mong muốn.

- **Phân bố nhãn:** Cà phê 39, Không rõ 24, AI 4, Tiếng Anh 2, Tìm việc 2. Mac App, Đồ ăn, Noted. update note và Vệ sinh mỗi nhóm 1 mục. Carepath và Kiếm thêm thu nhập không có mục nào. Chỉ Cà phê và Không rõ đạt ≥10 mục.
- **Chia nhóm:** calibration 63 mục, holdout 12 mục, theo seed cố định. Gate ≥150 nhãn và ≥10 mục mỗi nhóm không đạt, nên số dưới đây chỉ để tham khảo. Mỗi mục holdout tương đương 8,3 điểm phần trăm.
- **Link:** người dùng cho biết hầu hết link khó gán nhãn vì app chỉ có URL và `<title>`, nên thường chọn “Không rõ”. Cần bản mô tả link trước khi đánh giá lại link.

| Candidate | Ngưỡng / margin | Precision | Coverage holdout |
|---|---|---|---|
| Baseline tên topic (không phải AI) | — | 100% (8/8) | 66,7% |
| NL contextual, gốc hoặc mean-centered | 0,90 / 0,02 · 0,50 / 0,12 | 90% (9/10) | 83,3% |
| E5 fp16/int8 gốc | 0 / 0,04 | 100% (8/8) | 66,7% |
| E5 fp16/int8 mean-centered | 0,35 / 0,14 | 88,9% (8/9) | 75% |
| Vision feature-print 1-NN (5 ảnh) | 0,41 | 100% (1/1) | 20% |

- Lỗi duy nhất của các engine embedding là một link “Tiếng Anh” bị gán thành “AI”. Baseline trả “Không rõ” cho mục này.
- Engine thắng baseline nhiều nhất là NL contextual (+1 mục đúng, +2 mục được gán). Khác biệt này nằm trong sai số của 12 mục, nên **chưa có engine nào thắng baseline rõ ràng**. Theo Acceptance, chưa chốt engine dựa trên chất lượng.
- Vision trên lần chạy này: p95 99,2 ms/ảnh, cold load 334 ms, memory +38 MB.

## Gom chủ đề đánh giá (2026-11-17)

Người dùng chốt 6 chủ đề chính. Nhãn cũ được chuyển bằng một lần đổi `labels.json` trên iPhone, có bản gốc lưu cạnh file là `labels.before-20261117.json`. Chỉ `topic` và `secondaryTopics` thay đổi; ID mục, split, tag và ngày gán giữ nguyên. Màn gán nhãn DEBUG cũng chỉ còn 6 chủ đề này (cùng “Chủ đề khác…”).

| Chủ đề chính | Gồm nhãn cũ | Số nhãn (mục không ở Thùng rác) |
|---|---|---|
| Food&Drink | Cà phê, Đồ ăn | 40 |
| Etc. | Không rõ, ấn tay, Ghi chú, Hài hước, Vệ sinh | 15 |
| Work Hard | AI, Carepath, Kiếm thêm thu nhập, Tìm việc | 12 |
| Mac App | Mac App, IPA | 2 |
| Tiếng Anh | Tiếng Anh, English (chủ đề phụ) | 2 |
| Update Noted. | Noted. update note | 1 |

- 12 link fixture `example.com` đã được người dùng chuyển vào Thùng rác, nên evaluator bỏ qua. Nhãn “example”/“Example” của chúng vẫn nằm trong file nhưng không được tính.
- Không còn nhãn “Không rõ”: mục không rõ chủ đề giờ thuộc Etc., một nhóm “còn lại” và khó học hơn các nhóm khác.
- **Baseline từ khóa yếu đi do tên chủ đề:** baseline chỉ dò tên chủ đề trong nội dung. Các tên Food&Drink, Work Hard, Etc. hầu như không xuất hiện trong text, nên coverage của baseline sẽ giảm mạnh. Khi so với các lần trước, đừng hiểu điểm baseline giảm là engine embedding tốt lên.
- Gate vẫn chưa đạt: cần ≥150 nhãn và mỗi chủ đề ≥10. Mac App, Tiếng Anh và Update Noted. còn thiếu 8–9 mục mỗi chủ đề; tổng còn thiếu khoảng 78 nhãn.
- **2026-11-18: tách AI khỏi Work Hard** theo yêu cầu người dùng. 6 mục có nhãn gốc là AI được chuyển lại về AI; nhãn gán sau ngày 17 giữ nguyên. Bản trước khi tách lưu trên máy là `labels.before-20261118.json`. Số nhãn (mục không ở Thùng rác, 86 nhãn): Food&Drink 40, Etc. 17, AI 9, Work Hard 9, Tiếng Anh 3, Mac App 2, Update Noted. 2. Còn 4 ghi chú text mang nhãn “example”/“Example”; người dùng sẽ quyết định chuyển vào Thùng rác hay gán lại.

## Đánh giá lại sau khi có digest link (2026-11-16)

Thuộc [Phase 06 Đọc hiểu link](../plans/20261104-2113-link-understanding/phase-06-acceptance-and-reevaluation.md). Người dùng gán nhãn lại link dựa trên tóm tắt, rồi chạy “Chạy đánh giá local” trên iPhone 12 Pro, iOS 27.2.1, build 1.0 (1), lúc 14:33 UTC. Tóm tắt từ báo cáo xuất ra (chỉ có số đếm) và file nhãn (chỉ có chủ đề).

- **Nhãn:** 89 mục (30 ảnh đều có OCR, 26 link, 34 ghi chú, trong 90 mục). Calibration 75, holdout 14. Gate ≥150 nhãn và ≥10 mục mỗi nhóm vẫn chưa đạt, nên mọi số bên dưới chỉ để tham khảo. Mỗi mục holdout tương đương 7,1 điểm phần trăm.
- **Link “Không rõ” giảm:** 14 link thật (không tính 12 fixture `example.com`), chỉ còn **2/14** là “Không rõ”. Còn lại: AI 5, Kiếm thêm thu nhập 2, Tiếng Anh 1, Đồ ăn 1, IPA 1, Ghi chú 1, ấn tay 1. Ngày 2026-11-04, người dùng chọn “Không rõ” cho phần lớn link. Số đếm theo loại của lần đó không được lưu. Digest phủ 92,3% link (24/26).
- **Lẫn fixture:** 12 link fixture được gán nhãn “example” (7), “Example” (3), “Không rõ” (2). 2 trong 5 link holdout là fixture, nên số đo link bên dưới chỉ có ý nghĩa với 3 link thật trong holdout (AI 2, Tiếng Anh 1).

| Candidate | Precision | Coverage holdout | Link thật trong holdout (đúng / 3) |
|---|---|---|---|
| Baseline tên topic (không phải AI) | 100% (9/9) | 64,3% | 3 |
| E5 fp16 gốc (0,90 / 0,02) | 100% (8/8) | 57,1% | 1 |
| E5 fp16 mean-centered (0,55 / 0,06) | 100% (6/6) | 42,9% | 0 |
| E5 int8 (gốc / mean-centered) | như fp16 | như fp16 | 1 / 0 |
| Vision feature-print 1-NN (5 ảnh) | 100% (1/1) | 20% | — |
| NL contextual | không chạy: asset chưa tải, app không tự tải | — | — |

- Có digest, **baseline từ khóa** gán đúng cả 3 link thật trong holdout; ngày 2026-11-04 nó trả “Không rõ” cho link “Tiếng Anh”. E5 chỉ gán đúng 1/3. Không candidate nào gán sai. Khác biệt nằm trong sai số của 14 mục, nên **chưa có engine nào thắng baseline**.
- Tài nguyên E5: fp16 cold load 4,0 s (vượt gate 3 s), warm p95 7,1 ms, memory +24 MB. int8 cold load 7,5 s, memory +229 MB. Vision p95 121 ms/ảnh, cold load 294 ms, memory +45 MB.
- **Việc tiếp theo cho Phase 01 Lớp AI:** gom “example”/“Example” và loại fixture khỏi bộ nhãn, tải lại asset NL tiếng Việt, gán thêm nhãn tới ≥150 mục rồi chạy lại.

## Nguồn link trên iPhone (2026-11-04)

Thuộc [Phase 01 Đọc hiểu link](../plans/20261104-2113-link-understanding/phase-01-link-source-spike.md). Công cụ: màn gán nhãn DEBUG → **Nguồn link · DEBUG** → “Đo nguồn link”. Mỗi link chạy 4 chiến lược, mỗi chiến lược 1 lần, cách nhau ~1,2 s: GET mặc định của `URLSession`, GET với User-Agent Safari iOS, `LPMetadataProvider` (chỉ so tiêu đề), oEmbed công khai không token. Một chiến lược được tính “dùng được” khi không lỗi, không có login wall, và có mô tả ≥40 ký tự hoặc nội dung chính ≥200 ký tự. Mô tả giống hệt nhau ở ≥2 link khác nhau bị coi là boilerplate. File `link-sources.json` chỉ chứa domain đã chuẩn hóa, cờ, độ dài, hash và đánh giá Đủ/Không đủ của người dùng.

Build 1.0 (1), iOS 27.0.1, iPhone 12 Pro (iPhone13,3). Thư viện có 21 link: 8 Threads, 1 iCloud Notes, 12 `example.com`. 12 link `example.com` là dữ liệu fixture nên bị loại khỏi bảng.

- **Lượt 14:32 và 14:37 UTC (không hợp lệ):** Threads 8/8 lỗi `oversized`. Trang khoảng 600 KB, vượt giới hạn 512 KB, nên không đọc được meta. Đây là lỗi của công cụ đo. Đã sửa bằng cách đọc 512 KB đầu (`keepPrefixWhenOversized`).
- **Lượt 14:47 UTC (sau khi sửa):**

| Domain | Link | GET mặc định | GET UA Safari | LPMetadataProvider | oEmbed không token | Người dùng: đủ để gán |
|---|---|---|---|---|---|---|
| threads | 8 | 8/8 có og:description (76–487 ký tự) | 8/8, giống hệt GET mặc định | chỉ tiêu đề = tác giả | 0/8 (HTTP 400) | 7/8 |
| icloud.com | 1 | 0/1 (og:description 22 ký tự) | 0/1, giống hệt | chỉ tiêu đề | không có endpoint | 0/1 |

- **Threads:** og:title là “Tên (@handle) on Threads”, tức tác giả chứ không phải nội dung. og:description là nội dung bài, nằm trong khoảng 4 KB đầu trang. Cả 8 lần đều qua 1–2 redirect và bị cắt ở 512 KB. Không thấy login wall với link bài viết. Trang profile không đăng nhập (kiểm tra bằng curl) trả boilerplate “Join Threads… Log in with your Instagram.” Thời gian thường 1,0–1,4 s, chậm nhất 4,4 s. Với 1 bài, người dùng đánh giá chưa đủ dù có 127 ký tự mô tả.
- **iCloud Notes:** chỉ có tiêu đề (dòng đầu của ghi chú). Nội dung được tải bằng JavaScript, không có trong HTML.
- **Facebook, Instagram:** thư viện không có link nào, nên chưa có số đo thật.
- **Còn mở:** chỉ có 1 lượt hợp lệ, chưa đo lại ở thời điểm thứ hai như plan yêu cầu.

**Quyết định:**
1. Mặc định dùng 1 GET với User-Agent mặc định, đọc tối đa 512 KB đầu trang (không coi là lỗi khi vượt), theo thứ tự og → twitter → meta description → nội dung chính. UA Safari không mang lại gì thêm (hash mô tả giống hệt), nên không dùng.
2. Bỏ oEmbed (Threads cần token, IG/FB theo tài liệu cũng cần token) và bỏ `LPMetadataProvider` (chỉ trùng og:title).
3. Với Threads, og:title được lưu làm tác giả/tên trang, không làm tiêu đề nội dung; og:description là phần tóm tắt.
4. Ghi `loginWall` khi redirect tới trang đăng nhập hoặc mô tả khớp mẫu boilerplate (kể cả mô tả lặp ở nhiều link). Facebook/Instagram dùng cùng quy tắc này nhưng **chưa được xác minh trên dữ liệu thật**; cần đo khi thư viện có link của hai nguồn này.
5. Với iCloud Notes và các trang chỉ có tiêu đề, ghi trạng thái chỉ-có-tiêu-đề và gợi ý người dùng tự thêm ghi chú. Không chạy JavaScript ẩn trong bản đầu.

## Digest link trích xuất trên iPhone (2026-11-04)

Thuộc [Phase 02 Đọc hiểu link](../plans/20261104-2113-link-understanding/phase-02-extraction.md). Đo bằng chiến lược `extractiveDigest` (`fetchPage` + `ExtractiveLinkDigester`, `link-extractive-v1`), build 1.0 (1), iOS 27.0.1, iPhone 12 Pro, lượt 15:04 UTC. Không tính 12 link fixture `example.com`.

| Domain | Link | Digest `complete` | Người dùng: đủ để gán | So với Phase 01 |
|---|---|---|---|---|
| threads | 8 | 8/8 (tóm tắt 76–217 ký tự) | 8/8 | 8/8 dùng được; người dùng 7/8 |
| icloud.com | 1 | 0/1 (`titleOnly`) | 0/1 | như Phase 01 |

Không có login wall. Mỗi link mất 1,05–2,41 s, gồm cả tải. Có 1 og:title Threads không khớp mẫu tác giả nên vẫn được giữ làm tiêu đề.

## Nghiệm thu digest link trên iPhone (2026-11-15)

Thuộc [Phase 06 Đọc hiểu link](../plans/20261104-2113-link-understanding/phase-06-acceptance-and-reevaluation.md). Đo bằng nút “Đọc lại tất cả link và đo” trong màn DEBUG, chạy runner thật, mỗi link 1 request. Engine `link-extractive-v1`, không bật API, máy iPhone 12 Pro, lượt 04:46 UTC. Nguồn số liệu là `link-digest-report.json`, chỉ chứa domain và số đếm. Thư viện có 25 link; 12 link fixture `example.com` bị loại, còn **13 link thật**.

| Domain | Link | `complete` | `titleOnly` | `loginWall` | `unreachable`/`failed` | p50 / p95 |
|---|---|---|---|---|---|---|
| facebook | 1 | 1 | 0 | 0 | 0 | 1,46 s (1 mẫu) |
| instagram | 0 | — | — | — | — | — |
| threads | 10 | 10 | 0 | 0 | 0 | 1,14 s / 1,69 s |
| icloud.com | 1 | 0 | 1 | 0 | 0 | 1,65 s (1 mẫu) |
| penciltest.ai | 1 | 1 | 0 | 0 | 0 | 0,52 s (1 mẫu) |
| **13 link thật** | 13 | **12** | 1 | 0 | 0 | p95 ≤ 1,69 s |

- Đây là lần đầu có dữ liệu Facebook: 1/1 `complete`, không bị nhận là login wall. Người dùng xem trên máy và thấy thẻ không có tóm tắt dùng được. Đọc store trên máy (chỉ metadata) cho thấy mô tả chỉ có 4 từ và nằm sẵn trong og:title. Digester v1 chỉ loại mô tả trùng hẳn tiêu đề, nên tính nhầm là `complete`. Từ `link-extractive-v2`, mô tả nằm trong tiêu đề bị bỏ, nên link này sẽ là `titleOnly`. Từ `v3`, tiêu đề dạng `đoạn trích | tên | …` được tách: phần đầu làm tiêu đề, phần sau làm dòng tác giả/trang. Người dùng đã chọn cách này (2026-11-16) thay vì chạy WKWebView ẩn. Tính thực tế: Facebook **0/1** có tóm tắt dùng được, mới có một mẫu. Instagram vẫn chưa có link nào.
- Threads giữ 10/10 `complete` (so với 8/8 ngày 2026-11-04). iCloud Notes vẫn chỉ có tiêu đề, như Phase 01 dự đoán.
- Thời gian là tải + trích xuất, không gồm API. p95 của 13 link thật bằng giá trị lớn nhất (nearest-rank với 13 mẫu). Chưa đo việc lưu link mới khi runner đang chạy.

## Quy trình đo trước quyết định

1. Trên thư viện mục tiêu, ghi số mục từng loại, ảnh có/không OCR; gán nhãn ít nhất 150 mục và ít nhất 10 mục mỗi nhóm nếu dữ liệu đủ. Người dùng mô tả Carepath và nhóm mơ hồ bằng 3–5 ví dụ. Giữ holdout cố định.
2. Dùng cùng input của `Item` cho mọi candidate: title do người dùng viết, body, tags, OCR, domain đã bỏ query/fragment, nhãn Vision; og:description chưa lưu nên phải đánh dấu là thiếu. Chia đoạn theo giới hạn token và dùng pooling nhất quán. Không đưa dữ liệu cá nhân vào repo.
3. Chỉnh ngưỡng nhận và khoảng cách top-1/top-2 trên calibration; unknown nếu mơ hồ. Với ảnh không chữ, so nhãn Vision và feature print k-NN với ảnh đã gán. Đo gợi ý tag và recall@10 bằng 10 câu truy vấn mẫu.
4. Báo confusion theo **từng nhóm và từng loại mục** trên holdout, precision nhóm chính ≥85%, coverage text ≥70%, so với baseline. Báo rõ kích thước holdout và khoảng sai số; score cosine không phải xác suất.
5. Gate iPhone 12 Pro: cold load ≤3 s, warm p95 text ≤300 ms/mục, Vision ≤500 ms/ảnh, memory delta ≤250 MB, batch 50 mục không chậm thao tác lưu; ghi dung lượng app tăng và `engineVersion`/threshold. Simulator không thay thế phép đo này.

**Quyết định hiện tại:** chưa đủ bằng chứng chọn engine hay bật phân nhóm tự động. Không đổi schema `library.store`, không cài model vào app, không ghi tiêu đề hay topic vào dữ liệu người dùng. Phase 02 vẫn phụ thuộc kết quả của Phase 01.


## Link Phase 05 — chất lượng Groq so với trích xuất (2026-11-16)

Người dùng tự lưu khóa Groq vào Keychain trên iPhone, rồi dùng màn DEBUG “So sánh bản API với bản trích xuất”. Model `openai/gpt-oss-20b`, endpoint mặc định, lượt 14:53 UTC. Có 12 link thật đang `complete`: Threads 10, penciltest.ai 1, chungchi365.com 1. Fixture `example.com`, Facebook và iCloud Notes (`titleOnly`) bị bỏ qua. File `digest-comparison.json` chỉ chứa domain và lựa chọn.

| Domain | Link | API tốt hơn | Ngang nhau | Trích xuất tốt hơn | API lỗi |
|---|---|---|---|---|---|
| threads | 10 | 4 | 6 | 0 | 0 |
| chungchi365.com | 1 | 1 | 0 | 0 | 0 |
| penciltest.ai | 1 | 0 | 1 | 0 | 0 |
| **Tổng** | 12 | **5** | 7 | 0 | 0 |

- Gọi API thật 12/12 thành công, JSON hợp lệ, không phải dùng bản dự phòng.
- API tốt hơn ở 5/12 (42%), chưa phải đa số. Không link nào API làm kém đi.
- **Quyết định theo Acceptance Phase 05:** gate “tốt hơn trên đa số link” không đạt. Giữ tính năng **mặc định tắt** và không khuyến nghị bật. Người dùng vẫn tự bật được; khi bật, chất lượng không kém bản trích xuất trên mẫu này.

## Link Phase 05 — nhà cung cấp API tùy chọn (2026-11-05)

Người dùng đã chọn **Groq** trong phiên triển khai ngày 2026-11-05. Client mặc định dùng `https://api.groq.com/openai/v1/chat/completions`, model `openai/gpt-oss-20b`; endpoint/model chỉnh được. Không gọi API thật trong kiểm chứng, chưa đo chất lượng tiếng Việt hoặc kết luận bản API tốt hơn bản trích xuất.

Nguồn chính thức kiểm tra ngày 2026-11-05:

- [Billing FAQs](https://console.groq.com/docs/billing-faqs): free tier; phương thức thanh toán cần khi nâng lên Developer. [Hạn mức](https://console.groq.com/docs/rate-limits) liệt kê GPT-OSS 20B trong free plan. Hạn mức thực tế theo tài khoản, có thể đổi.
- [Services Agreement §8.2](https://console.groq.com/docs/legal/services-agreement): dữ liệu người dùng cung cấp cho prompting/fine-tuning/customization chỉ được dùng để cung cấp dịch vụ cho chính khách hàng. Đây là cơ sở chọn theo yêu cầu không dùng dữ liệu để huấn luyện chung; không đồng nghĩa không lưu dữ liệu.
- [Your Data](https://console.groq.com/docs/your-data): inference không lưu nội dung theo mặc định; ngoại lệ sự cố/lạm dụng có thể lưu đến 30 ngày. Usage metadata vẫn được thu thập. Có thể bật Zero Data Retention ở Groq Console.
- [Models](https://console.groq.com/docs/models) và [Structured Outputs](https://console.groq.com/docs/structured-outputs): GPT-OSS 20B có trong danh sách production, hỗ trợ JSON. App dùng JSON mode và tự kiểm tra đúng hai trường title/summary, giới hạn 80/300 ký tự; prompt yêu cầu tiếng Việt. Khả năng đáp ứng tiếng Việt với corpus Noted còn cần đo thực tế.

Payload chỉ là JSON gồm domain, title, description, mainText, tổng ≤2.000 ký tự; lấy text đã làm sạch, loại chuỗi URL HTTP(S)/www trong text. Trang login wall hoặc chỉ có tiêu đề không gọi AI. Dữ liệu text vẫn có thể chứa thông tin riêng tư; màn bật có thông báo và màn xem trước dùng cùng hàm tạo payload với runner. Text trích xuất gốc vẫn làm đầu vào embedding; bản viết lại chỉ đổi title/summary và source=api, không biến nội dung sinh thành bằng chứng.

Client chung `RemoteTextGenerator` quản lý request envelope, Keychain và hạn mức 50 request/ngày (tính cả lần thử lại); API ảnh chưa được triển khai trong phase này. Không có queue cloud lưu trên đĩa. 5xx thử lại tối đa hai lần (đợi 1/2 giây); 429, offline, timeout, JSON sai không retry. 429 chặn thêm request trong phiên một giờ; ngân sách ngày lưu qua lần mở app. Tắt toggle hủy task, xóa queue trong bộ nhớ và bỏ kết quả trễ. Đổi endpoint/model tắt toggle để xác nhận lại. “Thử đọc lại” khi tắt tạo lại bản trích xuất; không gửi bù toàn bộ link cũ.

**Chưa nghiệm thu chất lượng:** cần người dùng nhập khóa trên iPhone và so sánh bản API/bản trích xuất trên đa số link đọc được. Giữ mặc định tắt và chưa khuyến nghị bật đến khi đạt gate này.

## Ảnh Phase 01 — ngôn ngữ của hai API Vision (2026-11-21)

Plan [Đọc hiểu ảnh](../plans/20261104-0902-ocr-image-summary/plan.md). iPhone 12 Pro, iOS 27.2.1, SDK iPhoneOS 27.2. Đo bằng `StructuredOCRTests/testBothEnginesRecognizeRenderedVietnameseArticle` trên ảnh render từ text tổng hợp, không dùng dữ liệu người dùng.

- `RecognizeTextRequest` và `RecognizeDocumentsRequest` trả về **cùng danh sách 33 ngôn ngữ, có `vi-Latn-VT`**. Vì vậy không cần nhánh dự phòng "API tài liệu không hỗ trợ vi".
- Ảnh tổng hợp gồm 1 tiêu đề và 2 đoạn: cả hai API đều trả về 3 khối. Thời gian 86–123 ms (text) và 132–160 ms (document) cho mỗi lần chạy, mới là 1 ảnh, chưa phải p95.
- Log Vision báo thiếu file `vi.lm/lm.dat` trong MobileAsset (asset mô hình ngôn ngữ tiếng Việt chưa tải). Nhận dạng vẫn đúng chữ có dấu, nhưng language correction tiếng Việt có thể yếu hơn cho tới khi iOS tải asset này. Cần chú ý khi chấm dấu trên ảnh thật.
- ~~Chưa đo~~ (đã đo 2026-12-07, xem section dưới): so sánh trên 27 ảnh thật (chấm dấu, p95, độ chính xác phân loại). Việc này cần người dùng chạy màn DEBUG "Đánh giá tóm tắt ảnh". File `image-digest-eval.json` chỉ có ID mục, thời gian, số khối và nhãn.

## Ảnh Phase 01 — so sánh hai API trên ảnh thật (2026-12-07)

Người dùng chạy DEBUG → "Đánh giá tóm tắt ảnh" trên iPhone 12 Pro và xuất `image-digest-eval.json` (`measuredAt` 2026-12-07T14:25:43Z, `schemaVersion` 1). File này chỉ có ID mục, thời gian, số khối và nhãn, không có text. Nó không được commit.

- Thư viện hiện có **37 ảnh** (không còn là 27). Người dùng gán loại và chấm dấu cho **30 ảnh**. 7 ảnh bị bỏ qua vì trùng nội dung với ảnh khác.
- Loại đúng trong 30 ảnh: **25 `other`, 5 `jobPosting`**, không có ảnh `article` hay `chat`.

| API | Dấu tiếng Việt (tốt / mất ít / hỏng) | Phân loại đúng | p50 | p95 | max |
|---|---|---|---|---|---|
| `RecognizeTextRequest` (text) | 30 / 0 / 0 | **27/30 (90%)** | 166 ms | 593 ms | 640 ms |
| `RecognizeDocumentsRequest` (document) | 30 / 0 / 0 | 26/30 (87%) | 185 ms | 413 ms | 565 ms |

Thời gian tính trên cả 37 ảnh, ảnh đã thu về cạnh dài 2400 px.

**Chọn `RecognizeTextRequest` (text).** Chất lượng dấu tiếng Việt của hai API như nhau. Người dùng thấy text dễ đọc hơn khi xem kết quả trên máy, và text phân loại đúng hơn 1 ảnh. Đổi lại, p95 của text cao hơn (593 so với 413 ms). Mức này vẫn chấp nhận được vì digest chạy nền. Cấu trúc đoạn của text được tự gom theo bounding box (`StructuredOCR.groupLines`).

Các ca phân loại sai (text):
- `jobPosting` → `chat` (cả hai API cùng sai): nhiều khối ngắn lệch trái/phải. Đây là nhầm giữa hai loại chính.
- `jobPosting` → `article` (document đoán `other`): nhầm giữa hai loại chính.
- `other` → `article`: text chỉ có 2 khối.

Với document, ngoài ca `jobPosting` → `chat` ở trên còn có `jobPosting` → `other` và 2 ảnh `other` → `chat`.

Giới hạn của kết quả:
- Recall `jobPosting` chỉ 3/5 trên cả hai API.
- `article` và `chat` **chưa có ảnh thật nào** để kiểm. Độ chính xác 90% chủ yếu đến từ `other`.
- 23/37 ảnh cho kết quả gần như giống hệt nhau (text 1 khối, document 3 khối, khoảng 160–190 ms). Đây có thể là các ảnh cùng dạng. Chưa kiểm tra thêm.
- Theo plan, luật chưa được chỉnh theo các ca sai này để tránh overfit. Ghi lại để xem xét ở Phase 03.

