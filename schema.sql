-- MES 场景 SQL 练习库（PostgreSQL 16）
-- 用途：重拾标准 SQL，覆盖单表查询、聚合、多表关联、子查询、日期函数与执行计划。
-- 执行方式与题目见同目录 README.md。
-- 说明：全部数据均为构造的示例数据，不对应任何真实企业或真实生产记录。

DROP TABLE IF EXISTS lot_step, lot, work_order, equipment, lot_event CASCADE;

-- 设备主数据：一台设备对应一道工序区域
CREATE TABLE equipment (
    equipment_id  text PRIMARY KEY,
    name          text NOT NULL,
    area          text NOT NULL,
    status        text NOT NULL CHECK (status IN ('RUN', 'IDLE', 'DOWN', 'PM')),
    install_date  date NOT NULL
);

-- 工单：一张工单对应一个产品代码与一批计划产量
CREATE TABLE work_order (
    order_id      text PRIMARY KEY,
    product_code  text NOT NULL,
    qty           integer NOT NULL CHECK (qty > 0),
    priority      smallint NOT NULL CHECK (priority BETWEEN 1 AND 5),
    created_at    timestamptz NOT NULL,
    due_date      date NOT NULL,
    status        text NOT NULL CHECK (status IN ('OPEN', 'RUNNING', 'DONE', 'HOLD'))
);

-- 批次：一个批次是工单的执行单位，良率在完工之后才有值
CREATE TABLE lot (
    lot_id        text PRIMARY KEY,
    order_id      text NOT NULL REFERENCES work_order (order_id),
    wafer_count   integer NOT NULL CHECK (wafer_count > 0),
    started_at    timestamptz,
    completed_at  timestamptz,
    yield_pct     numeric(5, 2) CHECK (yield_pct BETWEEN 0 AND 100),
    status        text NOT NULL CHECK (status IN ('WAIT', 'RUN', 'DONE', 'SCRAP'))
);

-- 批次经过的工序记录：一个批次会经过多道工序，每道工序在一台设备上完成
CREATE TABLE lot_step (
    step_id       bigserial PRIMARY KEY,
    lot_id        text NOT NULL REFERENCES lot (lot_id),
    equipment_id  text NOT NULL REFERENCES equipment (equipment_id),
    step_no       smallint NOT NULL,
    step_name     text NOT NULL,
    started_at    timestamptz NOT NULL,
    ended_at      timestamptz,
    result        text CHECK (result IN ('OK', 'NG', 'ABORT'))
);

-- 事件流水：只用于第 20 题的执行计划对比，行数较多
CREATE TABLE lot_event (
    event_id      bigserial PRIMARY KEY,
    lot_id        text NOT NULL,
    event_type    text NOT NULL,
    occurred_at   timestamptz NOT NULL
);

INSERT INTO equipment (equipment_id, name, area, status, install_date) VALUES
    ('EQ-01', '光刻机-1', '光刻', 'RUN',  '2023-05-12'),
    ('EQ-02', '光刻机-2', '光刻', 'PM',   '2024-03-08'),
    ('EQ-03', '刻蚀机-1', '刻蚀', 'RUN',  '2022-11-20'),
    ('EQ-04', '刻蚀机-2', '刻蚀', 'DOWN', '2024-07-01'),
    ('EQ-05', '薄膜机-1', '薄膜', 'RUN',  '2023-09-15'),
    ('EQ-06', '薄膜机-2', '薄膜', 'DOWN', '2025-01-22');

INSERT INTO work_order (order_id, product_code, qty, priority, created_at, due_date, status) VALUES
    ('WO-1001', 'P-A01',  500, 1, '2026-11-02 08:00+08', '2026-11-30', 'OPEN'),
    ('WO-1002', 'P-A01',  300, 2, '2026-11-03 09:00+08', '2026-12-05', 'OPEN'),
    ('WO-1003', 'P-B02', 1000, 3, '2026-11-05 10:00+08', '2026-12-10', 'RUNNING'),
    ('WO-1004', 'P-B02',  200, 2, '2026-11-08 08:30+08', '2026-12-15', 'OPEN'),
    ('WO-1005', 'P-C01',  750, 1, '2026-11-10 07:00+08', '2026-11-28', 'DONE'),
    ('WO-1006', 'P-C01',  400, 3, '2026-11-12 09:00+08', '2026-12-08', 'RUNNING'),
    ('WO-1007', 'P-D02',  600, 1, '2026-11-15 08:00+08', '2026-12-20', 'OPEN'),
    ('WO-1008', 'P-D02',  250, 4, '2026-11-18 09:30+08', '2026-12-22', 'HOLD');

INSERT INTO lot (lot_id, order_id, wafer_count, started_at, completed_at, yield_pct, status) VALUES
    ('LOT-001', 'WO-1001', 25, '2026-11-01 09:00+08', '2026-11-05 14:20+08', 98.20, 'DONE'),
    ('LOT-002', 'WO-1001', 25, '2026-11-02 08:30+08', '2026-11-06 10:05+08', 97.60, 'DONE'),
    ('LOT-003', 'WO-1001', 25, '2026-11-04 09:10+08', NULL, NULL, 'RUN'),
    ('LOT-004', 'WO-1003', 25, '2026-11-06 07:50+08', NULL, NULL, 'RUN'),
    ('LOT-005', 'WO-1003', 25, '2026-11-07 08:00+08', NULL, NULL, 'RUN'),
    ('LOT-006', 'WO-1003', 25, NULL, NULL, NULL, 'WAIT'),
    ('LOT-007', 'WO-1005', 25, '2026-11-10 07:30+08', '2026-11-14 16:40+08', 99.10, 'DONE'),
    ('LOT-008', 'WO-1005', 25, '2026-11-11 07:20+08', '2026-11-15 18:00+08', 96.80, 'DONE'),
    ('LOT-009', 'WO-1005', 25, '2026-11-12 08:10+08', '2026-11-16 09:30+08', 41.50, 'SCRAP'),
    ('LOT-010', 'WO-1006', 25, '2026-11-13 09:00+08', NULL, NULL, 'RUN'),
    ('LOT-011', 'WO-1006', 25, '2026-11-14 09:00+08', NULL, NULL, 'RUN'),
    ('LOT-012', 'WO-1006', 25, '2026-11-15 09:00+08', NULL, NULL, 'RUN'),
    ('LOT-013', 'WO-1007', 25, '2026-11-16 08:00+08', NULL, NULL, 'RUN'),
    ('LOT-014', 'WO-1007', 25, NULL, NULL, NULL, 'WAIT'),
    ('LOT-015', 'WO-1007', 25, NULL, NULL, NULL, 'WAIT'),
    ('LOT-016', 'WO-1002', 25, '2026-11-17 08:30+08', '2026-11-24 10:00+08', 93.50, 'DONE'),
    ('LOT-017', 'WO-1002', 25, '2026-11-18 08:30+08', NULL, NULL, 'RUN'),
    ('LOT-018', 'WO-1002', 25, '2026-11-19 08:30+08', NULL, NULL, 'RUN'),
    ('LOT-019', 'WO-1004', 25, '2026-11-20 08:30+08', NULL, NULL, 'RUN'),
    ('LOT-020', 'WO-1004', 25, NULL, NULL, NULL, 'WAIT');

-- 工序记录：每个已经开工的批次经过光刻、刻蚀、薄膜三道工序。
-- 光刻固定排给 EQ-01，用于构造「从未被使用过的设备」；刻蚀与薄膜按批次号分流，用于构造设备负载差异。
-- 状态为 RUN 的批次，第三道工序尚未结束，因此 ended_at 与 result 为 NULL。
INSERT INTO lot_step (lot_id, equipment_id, step_no, step_name, started_at, ended_at, result)
SELECT l.lot_id,
       CASE s.step_no
           WHEN 1 THEN 'EQ-01'
           WHEN 2 THEN CASE WHEN (x.n % 4) = 0 THEN 'EQ-04' ELSE 'EQ-03' END
           ELSE CASE WHEN x.n < 15 THEN 'EQ-05' ELSE 'EQ-06' END
       END,
       s.step_no,
       s.step_name,
       l.started_at + (s.step_no * interval '8 hours'),
       CASE
           WHEN l.status = 'RUN' AND s.step_no = 3 THEN NULL
           ELSE l.started_at + (s.step_no * interval '8 hours')
                + ((4 + ((x.n * s.step_no) % 4)) * interval '1 hour')
       END,
       CASE
           WHEN l.status = 'SCRAP' AND s.step_no = 3 THEN 'NG'
           WHEN (x.n % 5) = 0 AND s.step_no = 2 THEN 'NG'
           WHEN l.status = 'RUN' AND s.step_no = 3 THEN NULL
           ELSE 'OK'
       END
FROM lot l
CROSS JOIN (VALUES (1, '光刻'), (2, '刻蚀'), (3, '薄膜')) AS s(step_no, step_name)
CROSS JOIN LATERAL (SELECT substring(l.lot_id FROM 5)::integer AS n) AS x
WHERE l.status <> 'WAIT';

-- 历史事件：两万行，时间跨度约五十五天，用于观察有无索引时执行计划的差别。
INSERT INTO lot_event (lot_id, event_type, occurred_at)
SELECT 'LOT-' || lpad(((g % 20) + 1)::text, 3, '0'),
       (ARRAY['MOVE_IN', 'MOVE_OUT', 'HOLD', 'RELEASE', 'MEASURE'])[(g % 5) + 1],
       timestamptz '2026-09-01 00:00+08' + (g * interval '4 minutes')
FROM generate_series(1, 20000) AS g;

-- 常用索引：关联字段建索引；started_at 故意不建，留给第 20 题做对照。
CREATE INDEX idx_lot_order_id ON lot (order_id);
CREATE INDEX idx_lot_step_lot_id ON lot_step (lot_id);
CREATE INDEX idx_lot_step_equipment_id ON lot_step (equipment_id);

ANALYZE;
