docker exec -it starrocks-fe mysql -P 9030 -h 127.0.0.1 -u root --prompt="StarRocks > "

CREATE EXTERNAL CATALOG IF NOT EXISTS 'chatbot'
COMMENT "External catalog to Apache Iceberg on MinIO"
PROPERTIES
(
  "type"="iceberg",
  "iceberg.catalog.type"="rest",
  "iceberg.catalog.uri"="http://iceberg-rest:8181",
  "iceberg.catalog.warehouse"="warehouse",
  "aws.s3.access_key"="admin",
  "aws.s3.secret_key"="password",
  "aws.s3.endpoint"="http://minio:9000",
  "aws.s3.enable_path_style_access"="true",
  "client.factory"="com.starrocks.connector.iceberg.IcebergAwsClientFactory"  
);

-- PKG_CHAT_LOG.PGET_DU_LIEU_CHAT 
CREATE TABLE PGET_DU_LIEU_CHAT (
    SENDER_ID STRING,
    INTENT_NAME_CLEANED STRING,
    CREATED_TIME DATETIME,
    ID_CHATLOG STRING,
    FINAL_INTENT STRING,
    STATUS_DELETE STRING
)
ENGINE=OLAP
DUPLICATE KEY(SENDER_ID)
DISTRIBUTED BY HASH(SENDER_ID) BUCKETS 4
PROPERTIES (
    "replication_num" = "1"
);

INSERT INTO PGET_DU_LIEU_CHAT
SELECT
    SENDER_ID,
    CASE
        WHEN INTENT_NAME = 'fallback' THEN INTENT_NAME
        WHEN INTENT_CONFIDENCE < NLU_THRESHOLD THEN 'bot_khong_hieu'
        ELSE INTENT_NAME
    END AS INTENT_NAME_CLEANED,
    CREATED_TIME,
    ID_CHATLOG,
    CASE
        WHEN INTENT_CONFIDENCE < NLU_THRESHOLD THEN INTENT_NAME
        ELSE UPDATED_INTENT
    END AS FINAL_INTENT,
    STATUS_DELETE
FROM chatbot.data.bot_ddvc_hcm_bot_predict;

---Bảng 2
-- Tạo bảng GET_LAST_MESS_BY_COUNT: Định nghĩa một bảng mới để lưu trữ kết quả
CREATE TABLE GET_LAST_MESS_BY_COUNT (
    -- Cột SENDER_ID: Lưu định danh duy nhất của người dùng (kiểu STRING)
    SENDER_ID STRING,
    -- Cột MESSAGE: Lưu nội dung câu chat cuối cùng (kiểu STRING)
    MESSAGE STRING,
    -- Cột CREATED_TIME: Lưu thời gian tạo bản ghi (kiểu DATETIME)
    CREATED_TIME DATETIME
)
-- ENGINE=OLAP: Sử dụng engine OLAP của StarRocks, phù hợp cho xử lý dữ liệu lớn và truy vấn phân tích
ENGINE=OLAP
-- DUPLICATE KEY(SENDER_ID): Chỉ định SENDER_ID là khóa trùng lặp, đảm bảo mỗi SENDER_ID chỉ xuất hiện một lần trong bảng
DUPLICATE KEY(SENDER_ID)
-- DISTRIBUTED BY HASH(SENDER_ID) BUCKETS 4: Phân phối dữ liệu theo hàm băm của SENDER_ID, chia thành 4 buckets để tối ưu hiệu suất
DISTRIBUTED BY HASH(SENDER_ID) BUCKETS 4
-- PROPERTIES ("replication_num" = "1"): Thiết lập số bản sao của dữ liệu là 1 (không nhân bản, tiết kiệm tài nguyên)
PROPERTIES ("replication_num" = "1");

-- Truy vấn INSERT: Chèn dữ liệu vào bảng GET_LAST_MESS_BY_COUNT
INSERT INTO GET_LAST_MESS_BY_COUNT
-- Chọn các cột để chèn vào bảng
SELECT
    -- SỬA ĐỔI 1: Sử dụng cột SENDER_ID trực tiếp từ bảng chatbot.data.bot_dvc_hcm
    -- Lý do: Dữ liệu không ở định dạng JSON, SENDER_ID là cột có sẵn chứa định danh người dùng
    SENDER_ID,
    -- SỬA ĐỔI 2: Sử dụng cột TEXT trực tiếp và đặt bí danh là MESSAGE
    -- Lý do: Cột TEXT chứa nội dung câu chat (ví dụ: "thủ tục cấp giấy xác nhận tình trạng hôn nhân"), được đổi tên thành MESSAGE để khớp với cấu trúc bảng
    TEXT AS MESSAGE,
    -- Chọn cột CREATED_TIME: Lưu thời gian tạo bản ghi để theo dõi thời điểm câu chat được gửi
    CREATED_TIME
-- Subquery: Xử lý dữ liệu để tìm câu chat cuối cùng cho mỗi SENDER_ID
FROM (
    SELECT
        -- Lấy cột SENDER_ID: Định danh người dùng (ví dụ: "f35e3ad0-3406-438a-a2bc-6bd80255248f")
        SENDER_ID,
        -- Lấy cột TEXT: Nội dung câu chat của người dùng
        TEXT,
        -- Lấy cột CREATED_TIME: Thời gian tạo bản ghi (kiểu DATETIME)
        CREATED_TIME,
        -- ROW_NUMBER(): Gán số thứ tự cho mỗi bản ghi trong nhóm SENDER_ID
        -- PARTITION BY SENDER_ID: Nhóm các bản ghi theo SENDER_ID
        -- ORDER BY CREATED_TIME DESC: Sắp xếp theo thời gian giảm dần để bản ghi mới nhất có rn = 1
        ROW_NUMBER() OVER (
            PARTITION BY SENDER_ID
            ORDER BY CREATED_TIME DESC
        ) AS rn
    -- Nguồn dữ liệu: Lấy từ bảng chatbot.data.bot_dvc_hcm
    -- SỬA ĐỔI 3: Giữ bảng chatbot.data.bot_dvc_hcm như trong mã gốc
    FROM chatbot.data.bot_ddvc_hcm_bot_predict
    -- SỬA ĐỔI 4: Thêm điều kiện CREATED_TIME >= '2024-07-01 00:00:00'
    -- Lý do: Giới hạn dữ liệu từ ngày 1 tháng 7 năm 2024, phù hợp với truy vấn SQL gốc trong file Excel
    WHERE CREATED_TIME >= '2024-07-01 00:00:00'
    -- SỬA ĐỔI 5: Thêm điều kiện kiểm tra SENDER_ID và TEXT không NULL
    -- Lý do: Đảm bảo chỉ lấy các bản ghi có SENDER_ID và TEXT hợp lệ, tránh chèn dữ liệu rỗng
    AND SENDER_ID IS NOT NULL
    AND TEXT IS NOT NULL
) t
-- Chỉ lấy bản ghi có rn = 1: Đảm bảo chỉ chèn câu chat cuối cùng cho mỗi SENDER_ID
WHERE rn = 1;


CREATE TABLE GET_LAST_MESS_BY_COUNT (
    SENDER_ID STRING,
    MESSAGE STRING,
    CREATED_TIME DATETIME
)
ENGINE=OLAP
DUPLICATE KEY(SENDER_ID)
DISTRIBUTED BY HASH(SENDER_ID) BUCKETS 4
PROPERTIES ("replication_num" = "1");

INSERT INTO GET_LAST_MESS_BY_COUNT
SELECT
    SENDER_ID,
    `TEXT` AS MESSAGE,
    CREATED_TIME
FROM (
    SELECT
        SENDER_ID,
        `TEXT`,
        CREATED_TIME,
        ROW_NUMBER() OVER (
            PARTITION BY SENDER_ID
            ORDER BY CREATED_TIME DESC
        ) AS rn
    FROM chatbot.data.bot_ddvc_hcm_bot_predict
    WHERE CREATED_TIME >= '2024-07-01 00:00:00'
    AND SENDER_ID IS NOT NULL
    AND `TEXT` IS NOT NULL
) t
WHERE rn = 1;

