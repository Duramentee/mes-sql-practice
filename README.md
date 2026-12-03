# MES 场景 SQL 练习

> 用途：为制造业信息化岗位的面试重拾标准 SQL，覆盖单表查询、聚合与分组、多表连接、子查询、日期函数与执行计划。
> 场景来源：MES 的四个基本概念，即工单、批次、设备与工序记录。
> 数据说明：`schema.sql` 中的全部数据都是构造出来的示例数据，不对应任何真实企业或真实生产记录。
> 环境要求：PostgreSQL 16 及以上。二十道题用到的语法在 16 与 17 之间没有差异，只有执行计划中的成本数值会随版本与数据量变化。

---

## 一、仓库内容

| 文件 | 用途 |
|---|---|
| `schema.sql` | 建表语句、初始数据与常用索引，执行一次即可得到完整的练习库 |
| `README.md` | 本文件：题目、参考答案、判定标准与方言对照 |
| `SQL-速查表.md` | 语法速查：子句执行顺序、单表查询、聚合与分组、多表连接、子查询、条件表达与空值、日期函数、集合运算、建删改、执行计划、常用函数、psql 元命令、Oracle 差异、题目与语法点对照 |
| `讲义-连接与分组.md` | 连接与分组的机制推演：三个最小例子，最后映射到第 4 题的数据形状 |
| `day1-1-5.sql` | 第 1 至 5 题的填空骨架，注释里写明每题的语法点、易错点与自查标准 |
| `docs/在-mac-上使用.md` | macOS 环境的搭建：OrbStack 容器方式、OrbStack Linux 机器方式、原生 Homebrew 方式，以及常见问题 |

---

## 二、快速开始

### 2.1 macOS（OrbStack 容器方式，三条命令）

```bash
docker run -d --name mes-sql -e POSTGRES_PASSWORD=postgres -p 5433:5432 -v mes-sql-data:/var/lib/postgresql/data postgres:16
docker exec -i mes-sql psql -U postgres < schema.sql
docker exec -it mes-sql psql -U postgres
```

| 命令 | 作用 |
|---|---|
| 第一条 | 在 OrbStack 中启动 PostgreSQL 16，宿主机用 5433 端口访问，数据保存在名为 `mes-sql-data` 的卷中 |
| 第二条 | 导入建表脚本，必须在 `schema.sql` 所在目录执行，`<` 由 macOS 的 shell 处理 |
| 第三条 | 进入交互式终端，之后可以开始写查询 |

完整说明与另外两种方式见 `docs/在-mac-上使用.md`。

### 2.2 Linux 与 WSL（本机 PostgreSQL）

| 步骤 | 命令 | 说明 |
|---:|---|---|
| 1 | `createdb mes_practice` | 以当前用户创建数据库并成为库的属主 |
| 2 | `psql -d mes_practice -f schema.sql` | 在 `schema.sql` 所在目录执行 |
| 3 | `psql -d mes_practice` | 进入交互式终端 |

`createdb` 与 `psql -f schema.sql` 必须由同一个角色执行，否则表的属主与登录角色不一致，查询时会报 `ERROR: permission denied for table equipment`。这条报错与密码、服务状态、数据库是否存在都没有关系，它说明连接已经成功，只是当前角色对这张表没有权限。

| 处理方式 | 命令 | 适用情形 |
|---|---|---|
| 授权 | `sudo -u postgres psql -d mes_practice -c "GRANT ALL ON ALL TABLES IN SCHEMA public TO <用户名>; GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO <用户名>;"` | 库里的数据需要保留 |
| 重建库 | `sudo -u postgres dropdb mes_practice`，然后 `createdb mes_practice`，再执行 `psql -d mes_practice -f schema.sql` | 库里的数据全部由脚本生成 |
| 换身份 | `sudo -u postgres psql -d mes_practice` | 只想临时跑几条查询 |

WSL 的发行版不是常驻虚拟机，关闭最后一个终端窗口之后大约 8 秒会被回收，里面的 PostgreSQL 随之停止，因此每次开机都需要重新启动一次服务；数据文件保存在发行版的文件系统内，重启不会丢失，`schema.sql` 只需执行一次。

---

## 三、二十道题

写作要求：先自己写，写完执行，执行结果与参考答案一致之后再做下一题。不要在写之前看第四节。

### 3.1 单表查询（第 1 至 3 题）

| 题号 | 题目 |
|---:|---|
| 1 | 列出全部设备的编号、名称、区域与安装日期，按安装日期从早到晚排序。 |
| 2 | 列出状态为 `DOWN` 的设备编号与名称。 |
| 3 | 列出状态为 `OPEN`、优先级小于等于 2 的工单，按交期从早到晚排序，只取前三条。 |

### 3.2 聚合与分组（第 4 至 7 题）

| 题号 | 题目 |
|---:|---|
| 4 | 统计每张工单下的批次数量与晶圆总数。没有任何批次的工单也要列出来，批次数量显示为 0。 |
| 5 | 统计每台设备参与的工序记录条数，按条数从多到少排序。 |
| 6 | 统计状态为 `DONE` 的批次数量与平均良率，平均良率保留两位小数。 |
| 7 | 找出工序记录条数大于等于 10 的设备编号与条数，按条数从多到少排序。 |

### 3.3 多表关联（第 8 至 12 题）

| 题号 | 题目 |
|---:|---|
| 8 | 统计每个产品代码对应的工单数量与计划总产量，按产品代码排序。 |
| 9 | 查询批次 `LOT-003` 的批次号、所属工单号、产品代码与优先级。 |
| 10 | 列出每台设备所在的区域，以及它加工过的批次号；同一个设备的同一批次只出现一次。 |
| 11 | 统计每张工单下已经完工的批次的晶圆总数，只统计状态为 `DONE` 的批次。 |
| 12 | 列出全部设备，以及它在工序记录中结果为 `NG` 的条数；没有 `NG` 记录的设备显示 0。 |

### 3.4 子查询与条件表达（第 13 至 16 题）

| 题号 | 题目 |
|---:|---|
| 13 | 找出良率低于同一产品代码平均良率的批次，列出批次号、产品代码与良率。 |
| 14 | 找出从未产生过任何工序记录的设备编号与名称。 |
| 15 | 把设备状态翻译成中文（`RUN` 为运行、`IDLE` 为空闲、`DOWN` 为故障、`PM` 为保养），并按中文状态统计设备数量。 |
| 16 | 找出仍在进行中的批次所对应的工单与当前停留的设备，列出批次号、产品代码、设备编号与工序名称。 |

### 3.5 日期函数与执行计划（第 17 至 20 题）

| 题号 | 题目 |
|---:|---|
| 17 | 按天统计 2026 年 11 月的工序记录条数，按日期排序。 |
| 18 | 找出耗时超过 6 小时的工序记录，列出记录号、批次号、设备编号与耗时，按耗时从长到短排序。 |
| 19 | 计算每个已完工批次从开始到完成的总时长，单位为小时，保留一位小数，按时长从长到短排序。 |
| 20 | 对 `lot_event` 表执行按时间范围查询，先用 `EXPLAIN ANALYZE` 观察执行计划；然后为 `occurred_at` 建立索引并执行一次 `ANALYZE`，再次观察执行计划，说明两次的扫描方式为什么不同。 |

---

## 四、参考答案

答案按题号排列。写出与答案不同但结果正确的语句同样算通过，判定依据是结果集，不是语句的写法。

| 题号 | 参考答案 |
|---:|---|
| 1 | `SELECT equipment_id, name, area, install_date FROM equipment ORDER BY install_date;` |
| 2 | `SELECT equipment_id, name FROM equipment WHERE status = 'DOWN';` |
| 3 | `SELECT order_id, product_code, due_date FROM work_order WHERE status = 'OPEN' AND priority <= 2 ORDER BY due_date LIMIT 3;` |
| 4 | `SELECT o.order_id, COUNT(l.lot_id) AS lot_cnt, COALESCE(SUM(l.wafer_count), 0) AS wafers FROM work_order o LEFT JOIN lot l ON l.order_id = o.order_id GROUP BY o.order_id ORDER BY o.order_id;` |
| 5 | `SELECT e.equipment_id, e.name, COUNT(s.step_id) AS step_cnt FROM equipment e LEFT JOIN lot_step s ON s.equipment_id = e.equipment_id GROUP BY e.equipment_id, e.name ORDER BY step_cnt DESC, e.equipment_id;` |
| 6 | `SELECT COUNT(*) AS lot_cnt, ROUND(AVG(yield_pct), 2) AS avg_yield FROM lot WHERE status = 'DONE';` |
| 7 | `SELECT equipment_id, COUNT(*) AS step_cnt FROM lot_step GROUP BY equipment_id HAVING COUNT(*) >= 10 ORDER BY step_cnt DESC;` |
| 8 | `SELECT product_code, COUNT(*) AS order_cnt, SUM(qty) AS total_qty FROM work_order GROUP BY product_code ORDER BY product_code;` |
| 9 | `SELECT l.lot_id, l.order_id, o.product_code, o.priority FROM lot l JOIN work_order o ON o.order_id = l.order_id WHERE l.lot_id = 'LOT-003';` |
| 10 | `SELECT DISTINCT s.equipment_id, e.area, s.lot_id FROM lot_step s JOIN equipment e ON e.equipment_id = s.equipment_id ORDER BY s.equipment_id, s.lot_id;` |
| 11 | `SELECT o.order_id, SUM(l.wafer_count) AS done_wafers FROM work_order o JOIN lot l ON l.order_id = o.order_id WHERE l.status = 'DONE' GROUP BY o.order_id ORDER BY o.order_id;` |
| 12 | `SELECT e.equipment_id, e.name, COUNT(s.step_id) AS ng_cnt FROM equipment e LEFT JOIN lot_step s ON s.equipment_id = e.equipment_id AND s.result = 'NG' GROUP BY e.equipment_id, e.name ORDER BY ng_cnt DESC, e.equipment_id;` |
| 13 | `SELECT l.lot_id, o.product_code, l.yield_pct FROM lot l JOIN work_order o ON o.order_id = l.order_id WHERE l.yield_pct < (SELECT AVG(l2.yield_pct) FROM lot l2 JOIN work_order o2 ON o2.order_id = l2.order_id WHERE o2.product_code = o.product_code) ORDER BY l.lot_id;` |
| 14 | `SELECT e.equipment_id, e.name FROM equipment e WHERE NOT EXISTS (SELECT 1 FROM lot_step s WHERE s.equipment_id = e.equipment_id);` |
| 15 | `SELECT CASE status WHEN 'RUN' THEN '运行' WHEN 'IDLE' THEN '空闲' WHEN 'DOWN' THEN '故障' WHEN 'PM' THEN '保养' END AS status_cn, COUNT(*) AS eq_cnt FROM equipment GROUP BY status ORDER BY status;` |
| 16 | `SELECT l.lot_id, o.product_code, s.equipment_id, s.step_name FROM lot l JOIN work_order o ON o.order_id = l.order_id JOIN lot_step s ON s.lot_id = l.lot_id WHERE l.completed_at IS NULL AND s.ended_at IS NULL ORDER BY l.lot_id;` |
| 17 | `SELECT date_trunc('day', started_at)::date AS day, COUNT(*) AS step_cnt FROM lot_step WHERE started_at >= '2026-11-01' AND started_at < '2026-12-01' GROUP BY day ORDER BY day;` |
| 18 | `SELECT step_id, lot_id, equipment_id, ended_at - started_at AS duration FROM lot_step WHERE ended_at IS NOT NULL AND ended_at - started_at > interval '6 hours' ORDER BY duration DESC;` |
| 19 | `SELECT lot_id, ROUND(EXTRACT(EPOCH FROM (completed_at - started_at)) / 3600, 1) AS hours FROM lot WHERE completed_at IS NOT NULL AND started_at IS NOT NULL ORDER BY hours DESC;` |
| 20 | 第一次执行 `EXPLAIN ANALYZE SELECT * FROM lot_event WHERE occurred_at >= '2026-10-01' AND occurred_at < '2026-10-02';`；然后执行 `CREATE INDEX idx_lot_event_occurred ON lot_event (occurred_at); ANALYZE lot_event;`，再用同一条 `EXPLAIN ANALYZE` 重复一次。判定标准是能够说出两次执行计划中的扫描方式分别是哪一种，以及第二种扫描方式在什么条件下会被优化器选中。 |

### 4.1 需要理解的三个机制（不要求背，要求能解释）

| 机制 | 一句话解释 |
|---|---|
| `LEFT JOIN` 与 `INNER JOIN` 的差别 | 当左表的某一行在右表中没有匹配行时，`LEFT JOIN` 保留这一行并且把右表字段置为空，`INNER JOIN` 丢弃这一行；因此统计「没有子记录的父记录」时必须使用 `LEFT JOIN`。 |
| `HAVING` 与 `WHERE` 的差别 | `WHERE` 在分组之前筛选行，`HAVING` 在分组之后筛选组；条件中引用聚合函数时必须写在 `HAVING` 中。 |
| 索引为什么能加速范围查询 | 没有索引时数据库必须逐行比较，也就是全表扫描；建立 B 树索引之后，数据库可以按 `occurred_at` 的顺序快速定位一段连续区间，只读取区间内的行。行数很少的表即使建了索引，优化器也可能仍然选择全表扫描，因为顺序读取整张表的成本低于通过索引随机读取的成本。 |

连接与分组的完整机制推演见 `讲义-连接与分组.md`。

---

## 五、判定标准

| 判定项 | 通过标准 |
|---|---|
| 完成数量 | 30 分钟之内独立完成 18 道题以上 |
| 结果正确 | 每道题的结果集与参考答案一致；写法不同但结果一致也算通过 |
| 机制解释 | 能够解释 4.1 节列出的三个机制，不要求使用原话 |
| 执行计划 | 能够指出第一次与第二次执行计划中的扫描方式，并说明索引被选中的条件 |
| 方言差异 | 能够说出 `NVL`、`ROWNUM`、`(+)`、`DECODE` 四项在标准 SQL 中的对应写法 |

「结果集与参考答案一致」这条判定需要区分两种情况，否则会把写法差异误记成错误。题目文字点名了列清单的（例如第 1 题的四列、第 2 题的两列），列数不符即判为不通过，因为这确实违反了题面要求。题目文字只写「列出……工单」而没有点名列清单的（例如第 3 题），`SELECT *` 并不违反题面，它与参考答案的差别只是投影范围不同，此时按写法差异记录，判定依据仍然是行数与排序，不记为错误。判断属于哪一种，只看题面有没有出现具体的列名。

没有达到通过标准的题目，按题号记录下来，只记题号与缺少的知识点，不抄写整条语句。第二天只重做错题，不重做全部题目。

---

## 六、Oracle 与 PostgreSQL 的方言对照

| Oracle 写法 | 标准 SQL 或 PostgreSQL 写法 | 说明 |
|---|---|---|
| `NVL(x, 0)` | `COALESCE(x, 0)` | `COALESCE` 是标准函数，可以接受多个参数 |
| `ROWNUM <= 10` | `LIMIT 10` | 分页写法不同，标准写法使用 `OFFSET` 与 `FETCH` 也可以 |
| `a.column(+) = b.column` | `LEFT JOIN b ON ...` | Oracle 的旧式外连接语法已经被标准 `JOIN` 取代 |
| `SYSDATE` | `CURRENT_DATE`、`now()` | `CURRENT_DATE` 返回日期，`now()` 返回带时区的时间戳 |
| `TO_CHAR(d, 'YYYY-MM-DD')` | `TO_CHAR(d, 'YYYY-MM-DD')` 或 `d::date` | PostgreSQL 保留了 `TO_CHAR`，但类型转换更常用 `::` |
| `DECODE(a, 1, 'x', 'y')` | `CASE WHEN a = 1 THEN 'x' ELSE 'y' END` | 标准写法 |
| `SELECT 1 FROM DUAL` | `SELECT 1` | PostgreSQL 不需要 `DUAL` |
| `''` 与 `NULL` 等价 | `''` 与 `NULL` 是两个不同的值 | 这是两者最重要的语义差异；判断空值一律使用 `IS NULL` |
| 标识符默认大写 | 未加引号的标识符默认小写 | PostgreSQL 会把未加引号的标识符折叠为小写 |
| `VARCHAR2(n)` | `varchar(n)` 或 `text` | `VARCHAR2` 是 Oracle 专有类型 |
| `NUMBER` | `numeric`、`integer` | 按精度需求选择 |
| 字符串拼接 `\|\|` | 字符串拼接 `\|\|` | 两者相同，不需要改动 |
