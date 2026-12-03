# SQL 语法速查表（PostgreSQL 16 · MES 练习场景）

> 建立日期：2026-11-29。
> 用途：语法遗忘时按「要做什么」查表，不从头读教程。
> 配套文件：`schema.sql`（建表与初始数据）、`README.md`（二十道题与参考答案）。
> 使用方式：先看第一节的子句执行顺序，再按第十四节的「题目与语法点对照」定位到具体小节。

---

## 一、一条 SELECT 的书写顺序与执行顺序

书写顺序是给人看的，执行顺序由数据库决定，两者不同。理解执行顺序是理解「为什么别名在 WHERE 中不能用、为什么 HAVING 才能引用聚合」的唯一途径。

| 书写位置 | 子句 | 执行顺序 | 该阶段的作用 |
|---:|---|---:|---|
| 1 | `SELECT` | 5 | 决定最终输出哪些列，并计算表达式与聚合函数。 |
| 2 | `FROM` | 1 | 确定数据来源表，并建立表与表之间的连接关系。 |
| 3 | `WHERE` | 2 | 在分组之前逐行过滤，此处不能引用聚合函数，也不能引用 `SELECT` 中定义的列别名。 |
| 4 | `GROUP BY` | 3 | 把行按指定列合并成组，此后一行代表一个组。 |
| 5 | `HAVING` | 4 | 在分组之后按组过滤，此处可以引用聚合函数。 |
| 6 | `ORDER BY` | 6 | 对最终结果集排序，此处可以引用 `SELECT` 中定义的列别名。 |
| 7 | `LIMIT` / `OFFSET` | 7 | 在排序之后截取指定数量的行，截取依据是排序之后的顺序。 |

| 常见疑问 | 答案与机制依据 |
|---|---|
| 为什么 `WHERE cnt > 5` 会报错 | 因为 `WHERE` 在分组之前执行，此时还没有组，`cnt` 这类聚合结果尚未产生；按组过滤必须写在 `HAVING` 中。 |
| 为什么 `ORDER BY` 中可以使用 `SELECT` 里的别名 | 因为 `ORDER BY` 在 `SELECT` 之后执行，别名已经存在。 |
| 为什么 `LIMIT` 之前必须写 `ORDER BY` | 不写 `ORDER BY` 时，行的返回顺序由执行计划决定，`LIMIT` 截取的就是「碰巧先返回」的若干行，结果不可复现。 |

---

## 二、单表查询

| 场景 | 写法 | 说明 |
|---|---|---|
| 取全部列 | `SELECT * FROM equipment;` | 练习时可用，正式书写时应当列出需要的列名，避免表结构变化导致结果不稳定。 |
| 取指定列并改名 | `SELECT equipment_id AS 编号, name AS 名称 FROM equipment;` | `AS` 可以省略，但中文别名与含空格的别名必须用双引号包裹。 |
| 等值过滤 | `SELECT * FROM equipment WHERE status = 'DOWN';` | 字符串常量必须用单引号，双引号会被解释为标识符（列名）。 |
| 数值比较 | `WHERE priority <= 2` | 支持 `= <> != < <= > >=`，其中 `<>` 与 `!=` 等价。 |
| 多条件同时成立 | `WHERE status = 'OPEN' AND priority <= 2` | `AND` 的优先级高于 `OR`，混合使用时用括号明确分组。 |
| 任一条件成立 | `WHERE status = 'DOWN' OR status = 'PM'` | 同一列的多值匹配用 `IN` 更清晰。 |
| 多值匹配 | `WHERE status IN ('DOWN', 'PM')` | `IN` 等价于多个 `OR`，`NOT IN` 在列表含 `NULL` 时不会返回任何行。 |
| 区间匹配 | `WHERE priority BETWEEN 1 AND 3` | `BETWEEN` 包含两端，等价于 `>= 1 AND <= 3`。 |
| 模糊匹配 | `WHERE name LIKE '光刻机-%'` | `%` 匹配任意长度字符，`_` 匹配单个字符；大小写不敏感时用 `ILIKE`。 |
| 判空 | `WHERE completed_at IS NULL` | 空值不能用 `= NULL` 判断，因为 `NULL = NULL` 的结果是未知而不是真。 |
| 判非空 | `WHERE completed_at IS NOT NULL` | 第 18 题与第 19 题都依靠这个条件排除尚未结束的记录。 |
| 去重 | `SELECT DISTINCT area FROM equipment;` | `DISTINCT` 作用于整行，`SELECT DISTINCT a, b` 表示组合去重而不是只对 `a` 去重。 |
| 升序排序 | `ORDER BY install_date;` | 不写方向时默认 `ASC`。 |
| 降序排序 | `ORDER BY step_cnt DESC;` | 降序时必须显式写出 `DESC`。 |
| 多键排序 | `ORDER BY step_cnt DESC, equipment_id;` | 第一键相同时按第二键排序，用于让输出顺序可复现。 |
| 空值排序位置 | `ORDER BY completed_at DESC NULLS LAST;` | PostgreSQL 默认升序时 `NULL` 在最后、降序时 `NULL` 在最前，需要固定位置时显式指定。 |
| 取前 N 行 | `ORDER BY due_date LIMIT 3;` | 第 3 题使用；`LIMIT` 必须与 `ORDER BY` 配合才有确定含义。 |
| 跳过前 N 行再取 | `ORDER BY due_date LIMIT 10 OFFSET 20;` | `OFFSET` 在大表上代价较高，因为被跳过的行仍然需要被扫描。 |
| 标准分页写法 | `ORDER BY due_date OFFSET 0 ROWS FETCH FIRST 3 ROWS ONLY;` | 该写法符合 SQL 标准，PostgreSQL 与 Oracle 12c 之后都支持。 |

---

## 三、聚合与分组

| 场景 | 写法 | 说明 |
|---|---|---|
| 统计行数 | `SELECT COUNT(*) FROM equipment;` | `COUNT(*)` 统计行数，包含整行全为空的情况，用于「表里有多少行」。 |
| 统计某列非空值的数量 | `SELECT COUNT(completed_at) FROM lot;` | `COUNT(列)` 跳过 `NULL`，用于「有多少行填了这一列」。 |
| 统计不重复取值 | `SELECT COUNT(DISTINCT area) FROM equipment;` | 先对取值去重再计数。 |
| 求和 | `SELECT SUM(qty) FROM work_order;` | 全组皆为空时返回 `NULL`，需要 0 时套 `COALESCE`。 |
| 求平均 | `SELECT AVG(yield_pct) FROM lot WHERE status = 'DONE';` | 分母是非空值的个数，`NULL` 不参与平均。 |
| 求最值 | `SELECT MIN(install_date), MAX(install_date) FROM equipment;` | `MIN` 与 `MAX` 可以用于日期与文本类型。 |
| 按列分组统计 | `SELECT status, COUNT(*) FROM equipment GROUP BY status;` | `GROUP BY` 之后的每一行代表一个组。 |
| 分组后过滤 | `SELECT equipment_id, COUNT(*) AS c FROM lot_step GROUP BY equipment_id HAVING COUNT(*) >= 10;` | 聚合条件写在 `HAVING` 中。 |
| 保留两位小数 | `SELECT ROUND(AVG(yield_pct), 2) FROM lot;` | `ROUND(值, 小数位)` 对 `numeric` 类型按四舍五入处理。 |
| 把多行拼成一个字符串 | `SELECT order_id, string_agg(lot_id, ',' ORDER BY lot_id) FROM lot GROUP BY order_id;` | PostgreSQL 特有，Oracle 对应 `LISTAGG`。 |
| 条件聚合 | `SELECT COUNT(*) FILTER (WHERE result = 'NG') FROM lot_step;` | `FILTER` 只统计满足条件的行，是 PostgreSQL 的特有写法；标准写法是 `SUM(CASE WHEN ... THEN 1 ELSE 0 END)`。 |
| 分组时的列规则 | `SELECT equipment_id, name, COUNT(*) FROM equipment GROUP BY equipment_id, name;` | `SELECT` 中所有非聚合列都必须出现在 `GROUP BY` 中，PostgreSQL 会对此严格报错。 |

---

## 四、多表连接

| 场景 | 写法 | 说明 |
|---|---|---|
| 内连接 | `FROM lot l JOIN work_order o ON o.order_id = l.order_id` | 只保留两侧都能匹配上的行，任一表匹配不到就丢弃整行。 |
| 左外连接 | `FROM work_order o LEFT JOIN lot l ON l.order_id = o.order_id` | 保留左表全部行，右表匹配不到时右表字段全为 `NULL`；第 4 题与第 5 题使用。 |
| 右外连接 | `FROM lot l RIGHT JOIN work_order o ON o.order_id = l.order_id` | 保留右表全部行，等价于把两侧顺序对调的左外连接，实际书写中较少使用。 |
| 全外连接 | `FROM lot l FULL JOIN work_order o ON o.order_id = l.order_id` | 两侧的行都保留，任意一侧匹配不到就补 `NULL`。 |
| 交叉连接 | `FROM lot CROSS JOIN (VALUES (1),(2),(3)) AS s(n)` | 产生笛卡尔积，行数为两表行数之积；`schema.sql` 用这种方式为每个批次生成三道工序。 |
| 三表连接 | `FROM lot l JOIN work_order o ON o.order_id = l.order_id JOIN lot_step s ON s.lot_id = l.lot_id` | 每增加一张表就增加一个 `ON` 条件，连接顺序不影响语义但影响性能。 |
| 连接条件写在 `ON` 与写在 `WHERE` 的区别 | `LEFT JOIN lot_step s ON s.equipment_id = e.equipment_id AND s.result = 'NG'` 与 `LEFT JOIN lot_step s ON s.equipment_id = e.equipment_id WHERE s.result = 'NG'` | 写在 `ON` 中时，右表不满足条件的行视为「匹配失败」，左表仍然保留；写在 `WHERE` 中时，右表被补出来的 `NULL` 行会被过滤掉，结果退化为内连接。第 12 题必须写在 `ON` 中。 |
| 需要去重的连接 | `SELECT DISTINCT s.equipment_id, e.area, s.lot_id FROM ...` | 一对多连接会放大行数，`DISTINCT` 按整行组合去重；第 10 题使用。 |
| 自连接 | `FROM lot a JOIN lot b ON a.order_id = b.order_id AND a.lot_id < b.lot_id` | 同一张表取两个别名互相关联，用于比较同一组内的不同行。 |
| 表别名 | `FROM lot l JOIN work_order o ON o.order_id = l.order_id` | 别名用于缩短列引用并解决同名列的歧义，书写时必须给别名加 `ON` 条件所需的限定前缀。 |

---

## 五、子查询与公共表表达式

| 场景 | 写法 | 说明 |
|---|---|---|
| 标量子查询 | `SELECT (SELECT count(*) FROM lot) AS lot_cnt;` | 子查询返回单个值时可以作为 `SELECT` 列表中的一列。 |
| 子查询作为过滤值 | `WHERE yield_pct < (SELECT AVG(yield_pct) FROM lot)` | 子查询先算出平均值，外层按该值比较；返回多行会报错。 |
| 相关子查询 | `WHERE l.yield_pct < (SELECT AVG(l2.yield_pct) FROM lot l2 JOIN work_order o2 ON o2.order_id = l2.order_id WHERE o2.product_code = o.product_code)` | 子查询引用了外层的 `o.product_code`，因此每一行都会重新计算一次；第 13 题使用。 |
| `IN` 子查询 | `WHERE equipment_id IN (SELECT equipment_id FROM lot_step)` | 判断取值是否出现在子查询结果中，等价于与结果集做半连接。 |
| `NOT IN` 的 `NULL` 陷阱 | `WHERE equipment_id NOT IN (SELECT equipment_id FROM lot_step WHERE equipment_id IS NOT NULL)` | 子查询结果中只要有一个 `NULL`，整个 `NOT IN` 就恒为未知，外层返回零行；因此必须显式排除 `NULL`。 |
| `EXISTS` | `WHERE EXISTS (SELECT 1 FROM lot_step s WHERE s.equipment_id = e.equipment_id)` | 只判断是否存在匹配行，不关心返回的列内容，找到第一行即可停止。 |
| `NOT EXISTS` | `WHERE NOT EXISTS (SELECT 1 FROM lot_step s WHERE s.equipment_id = e.equipment_id)` | 用于「从未出现过」这类判断，比 `NOT IN` 安全，因为没有 `NULL` 语义问题；第 14 题使用。 |
| 派生表 | `SELECT * FROM (SELECT order_id, count(*) AS c FROM lot GROUP BY order_id) t WHERE c > 2;` | 子查询放在 `FROM` 中必须给别名，列别名在外层可以直接引用。 |
| 公共表表达式 | `WITH done AS (SELECT * FROM lot WHERE status = 'DONE') SELECT count(*) FROM done;` | `WITH` 把子查询提到语句开头，便于分段阅读与多次引用。 |
| 递归公共表表达式 | `WITH RECURSIVE t(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM t WHERE n < 5) SELECT * FROM t;` | 用于层级结构展开，本练习不使用。 |

---

## 六、条件表达与空值处理

| 场景 | 写法 | 说明 |
|---|---|---|
| 简单分支 | `CASE status WHEN 'RUN' THEN '运行' WHEN 'IDLE' THEN '空闲' END` | 对同一个表达式做等值比较时适用，缺少 `ELSE` 时未匹配的行返回 `NULL`。 |
| 条件分支 | `CASE WHEN yield_pct >= 95 THEN '优' WHEN yield_pct >= 90 THEN '良' ELSE '差' END` | 每个分支写完整条件，按书写顺序判断，第一个成立的分支决定结果。 |
| 空值替换 | `COALESCE(SUM(wafer_count), 0)` | 返回第一个非空参数，可以接受多个参数，用于把 `NULL` 显示为 0。 |
| 空值替换（两值） | `COALESCE(a, b)` 或 Oracle 的 `NVL(a, b)` | `COALESCE` 是标准函数，支持多参数。 |
| 把指定值转为空 | `NULLIF(qty, 0)` | 当两个参数相等时返回 `NULL`，常用于避免除零：`x / NULLIF(y, 0)`。 |
| 布尔转文本 | `CASE WHEN completed_at IS NULL THEN '未完工' ELSE '已完工' END` | 布尔表达式本身可以作为 `CASE WHEN` 的条件。 |
| 类型转换（简写） | `started_at::date` 或 `yield_pct::numeric(5,2)` | 该简写是 PostgreSQL 特有，语义等同 `CAST(started_at AS date)`。 |
| 类型转换（标准） | `CAST(qty AS text)` | 标准写法，可移植性更好。 |
| 空字符串与空值 | `WHERE note = ''` 与 `WHERE note IS NULL` 是两种不同的判断 | PostgreSQL 的 `''` 与 `NULL` 不相等，Oracle 把 `''` 当作 `NULL`，这是两者最重要的语义差异。 |

---

## 七、日期与时间

| 场景 | 写法 | 说明 |
|---|---|---|
| 当前时间 | `now()`、`current_timestamp` | `now()` 返回带时区的时间戳，事务内多次调用返回同一个值。 |
| 当前日期 | `current_date` | 返回 `date` 类型，不含时间部分。 |
| 时间加减 | `started_at + interval '8 hours'` | `interval` 字面量可以写成 `'8 hours'`、`'2 days'`、`'1 month'`。 |
| 时间差 | `ended_at - started_at` | 两个时间戳相减得到 `interval` 类型。 |
| 时间差比较 | `WHERE ended_at - started_at > interval '6 hours'` | 第 18 题使用，直接与 `interval` 常量比较。 |
| 截断到某粒度 | `date_trunc('day', started_at)` | 支持 `second`、`minute`、`hour`、`day`、`week`、`month`、`quarter`、`year`。 |
| 按天分组 | `SELECT date_trunc('day', started_at)::date AS day, count(*) FROM lot_step GROUP BY day ORDER BY day;` | 先截断再按别名分组，`GROUP BY` 可以引用 `SELECT` 中的表达式或别名；第 17 题使用。 |
| 取某个部分 | `EXTRACT(YEAR FROM install_date)`、`EXTRACT(EPOCH FROM interval '2 hours')` | `EPOCH` 返回总秒数，用于把 `interval` 换算成秒。 |
| 时间差换算为小时 | `EXTRACT(EPOCH FROM (completed_at - started_at)) / 3600` | 先换算为秒再除以 3600，最后用 `ROUND` 保留小数；第 19 题使用。 |
| 按时间段过滤 | `WHERE started_at >= '2026-11-01' AND started_at < '2026-12-01'` | 用「大于等于起点、小于终点」的半开区间，避免 `BETWEEN` 在含时间部分时漏掉最后一天。 |
| 日期格式化 | `TO_CHAR(install_date, 'YYYY-MM-DD')` | 返回文本；反向转换用 `TO_DATE('2026-11-28', 'YYYY-MM-DD')`。 |
| 时区处理 | `occurred_at AT TIME ZONE 'Asia/Shanghai'` | 把带时区时间戳转换到指定时区再显示。 |

---

## 八、集合运算

| 场景 | 写法 | 说明 |
|---|---|---|
| 合并并去重 | `SELECT equipment_id FROM equipment UNION SELECT equipment_id FROM lot_step` | 结果去重，需要排序时开销较大。 |
| 合并但保留重复 | `... UNION ALL ...` | 不去重，性能更好，允许重复行。 |
| 取交集 | `... INTERSECT ...` | 只保留两侧都出现的行。 |
| 取差集 | `... EXCEPT ...` | 只保留左侧有、右侧没有的行；Oracle 对应 `MINUS`。 |
| 列数与类型要求 | 参与集合运算的两条查询必须列数相同、对应列类型兼容 | 否则直接报错，列名以第一条查询为准。 |

---

## 九、数据定义与数据修改

| 场景 | 写法 | 说明 |
|---|---|---|
| 建表 | `CREATE TABLE t (id text PRIMARY KEY, qty integer NOT NULL CHECK (qty > 0));` | 列定义顺序为「名称 类型 约束」。 |
| 常用约束 | `PRIMARY KEY`、`UNIQUE`、`NOT NULL`、`CHECK (...)`、`REFERENCES 父表(列)` | 外键要求被引用列具有主键或唯一约束。 |
| 建索引 | `CREATE INDEX idx_lot_event_occurred ON lot_event (occurred_at);` | 索引名建议写成「表名加列名」，便于后续删除与排查。 |
| 唯一索引 | `CREATE UNIQUE INDEX ... ON ...` | 同时提供去重保证与查询加速。 |
| 删除索引 | `DROP INDEX idx_lot_event_occurred;` | 删除后优化器不再考虑该路径。 |
| 查看索引 | `\d lot_event` | 该元命令列出表结构、约束与索引。 |
| 插入单行 | `INSERT INTO equipment (equipment_id, name, area, status, install_date) VALUES ('EQ-07', '量测机-1', '量测', 'IDLE', '2026-01-01');` | 列清单可以省略，但省略后必须按建表顺序给出全部列。 |
| 插入多行 | `INSERT INTO t (a) VALUES (1), (2), (3);` | 一次语句插入多行，比多次单行插入开销小。 |
| 插入查询结果 | `INSERT INTO t (a) SELECT equipment_id FROM equipment;` | `INSERT ... SELECT` 用于批量复制或迁移。 |
| 冲突时忽略 | `INSERT ... ON CONFLICT DO NOTHING;` | PostgreSQL 特有，用于重复执行不报错。 |
| 冲突时更新 | `INSERT ... ON CONFLICT (id) DO UPDATE SET qty = EXCLUDED.qty;` | `EXCLUDED` 代表本次试图插入的那一行。 |
| 更新 | `UPDATE lot SET status = 'DONE' WHERE lot_id = 'LOT-003';` | 忘记写 `WHERE` 会更新全部行，执行之前先用同条件的 `SELECT` 核对范围。 |
| 删除 | `DELETE FROM lot WHERE status = 'SCRAP';` | 同样先 `SELECT` 核对范围。 |
| 清空表 | `TRUNCATE TABLE lot_event;` | 比 `DELETE` 快，不可按条件过滤，并且默认不可回滚到语句之前的状态。 |
| 删表 | `DROP TABLE IF EXISTS lot CASCADE;` | `CASCADE` 同时删除依赖该表的对象，`schema.sql` 开头即使用该写法。 |
| 事务 | `BEGIN;` ... `COMMIT;` 或 `ROLLBACK;` | 把所有语句作为一个整体提交或撤销。 |

---

## 十、索引与执行计划（第 20 题相关）

| 场景 | 写法 | 说明 |
|---|---|---|
| 只看计划不执行 | `EXPLAIN SELECT * FROM lot_event WHERE occurred_at >= '2026-10-01' AND occurred_at < '2026-10-02';` | 只输出计划，不真正执行，因此不产生真实耗时。 |
| 看计划并实际执行 | `EXPLAIN ANALYZE SELECT ...;` | 真正执行语句并返回实际耗时与实际行数，用于对比估算是否准确。 |
| 只估算不实际执行 | `EXPLAIN (ANALYZE false, BUFFERS true) ...` | `BUFFERS` 用于观察读取了多少数据块。 |
| 更新统计信息 | `ANALYZE lot_event;` | 优化器依据统计信息估算行数，建索引之后必须重新收集。 |
| 全表扫描 | 计划中出现 `Seq Scan on lot_event` | 逐行读取整张表，适用于命中比例很高或者表很小的情况。 |
| 索引扫描 | 计划中出现 `Index Scan using idx_lot_event_occurred` | 通过索引定位行再回表取其余列，适用于命中比例较低的情况。 |
| 只读索引 | 计划中出现 `Index Only Scan` | 需要的列全部包含在索引中，不需要回表。 |
| 位图扫描 | 计划中出现 `Bitmap Index Scan` 与 `Bitmap Heap Scan` | 命中行数中等时先构建位图再按物理顺序读取。 |
| 选择依据 | 优化器比较「顺序读整表」与「随机读索引」的估算代价 | 行数很少的表即使建了索引，优化器仍可能选择全表扫描，因为顺序读的成本低于随机读。 |

---

## 十一、常用函数速查

| 类别 | 函数 | 说明 |
|---|---|---|
| 字符串 | `length(s)`、`upper(s)`、`lower(s)` | 长度、转大写、转小写。 |
| 字符串 | `substring(lot_id FROM 5)` | 从第 5 个字符取到末尾，`schema.sql` 用它从 `LOT-001` 取出批号。 |
| 字符串 | `lpad(s, 3, '0')`、`rpad(s, 3, ' ')` | 左补零与右补空格，`schema.sql` 用 `lpad` 生成 `LOT-001` 形式的编号。 |
| 字符串 | `trim(s)`、`replace(s, a, b)` | 去掉两端空白、替换子串。 |
| 字符串 | `s1 || s2` | 字符串拼接，与 Oracle 相同。 |
| 数值 | `ROUND(x, n)`、`CEIL(x)`、`FLOOR(x)`、`ABS(x)` | 四舍五入、向上取整、向下取整、绝对值。 |
| 数值 | `MOD(a, b)` 或 `a % b` | 取余，`schema.sql` 用取余把批次分流到不同设备。 |
| 通用 | `GREATEST(a, b)`、`LEAST(a, b)` | 取较大值与较小值，忽略 `NULL`。 |
| 通用 | `CAST(x AS 类型)` 或 `x::类型` | 类型转换。 |
| 排序相关 | `row_number() OVER (...)`、`rank() OVER (...)` | 窗口函数，本练习与面试范围都不要求。 |

---

## 十二、psql 元命令

| 场景 | 命令 | 说明 |
|---|---|---|
| 列出全部数据库 | `\l` | 用于确认 `mes_practice` 是否已经建立。 |
| 切换数据库 | `\c mes_practice` | 切换之后后续语句都在新库执行。 |
| 列出当前库的表 | `\dt` | 用于确认五张表是否已经建立。 |
| 查看表结构 | `\d lot` | 列出字段、类型、约束、索引。 |
| 查看索引 | `\di` | 列出当前库的全部索引。 |
| 查看执行时间 | `\timing` | 开关命令，开启后每条语句都输出耗时。 |
| 纵向显示结果 | `\x` | 开关命令，列很多时便于阅读。 |
| 打开编辑器写长语句 | `\e` | 保存退出后立即执行。 |
| 执行脚本文件 | `\i /tmp/q1.sql` | 路径由容器内的文件系统解析。 |
| 关闭分页器 | `\pset pager off` | 避免结果被 `less` 截住。 |
| 查看上次执行语句 | `\s` | 查看历史，便于改写。 |
| 退出 | `\q` | 只退出客户端，容器继续运行。 |

---

## 十三、Oracle 与 PostgreSQL 的关键差异（只看差异，不重读教程）

| 主题 | Oracle | PostgreSQL |
|---|---|---|
| 空值替换 | `NVL(x, 0)`、`NVL2(x, a, b)` | `COALESCE(x, 0)` |
| 分页 | `ROWNUM <= 10`、`FETCH FIRST 10 ROWS ONLY` | `LIMIT 10`、`FETCH FIRST 10 ROWS ONLY` |
| 外连接 | `a.col(+) = b.col` | `LEFT JOIN b ON ...` |
| 条件表达式 | `DECODE(a, 1, 'x', 'y')` | `CASE WHEN a = 1 THEN 'x' ELSE 'y' END` |
| 空字符串 | `''` 与 `NULL` 等价 | `''` 与 `NULL` 是两个不同的值 |
| 标识符大小写 | 未加引号时折叠为大写 | 未加引号时折叠为小写 |
| 类型 | `VARCHAR2(n)`、`NUMBER`、`DATE`（含时分秒） | `varchar(n)`、`text`、`numeric`、`integer`、`date`（不含时分秒）、`timestamp` |
| 伪表 | `SELECT 1 FROM DUAL` | `SELECT 1` |
| 字符串拼接 | `||` | `||`（相同） |
| 字符串聚合 | `LISTAGG(col, ',')` | `string_agg(col, ',')` |
| 日期转字符串 | `TO_CHAR(d, 'YYYY-MM-DD')` | `TO_CHAR(d, 'YYYY-MM-DD')` 或 `d::date` |
| 差集 | `MINUS` | `EXCEPT` |
| 自增列 | `SEQUENCE` 加触发器 | `GENERATED ALWAYS AS IDENTITY` 或 `bigserial` |

---

## 十四、二十道题与语法点对照

| 题号 | 主要语法点 | 对应小节 |
|---:|---|---|
| 1 | `SELECT` 列清单、`ORDER BY ... ASC` | 第二节 |
| 2 | `WHERE` 等值过滤、字符串常量用单引号 | 第二节 |
| 3 | `WHERE` 多条件、`ORDER BY`、`LIMIT` | 第一节、第二节 |
| 4 | `LEFT JOIN`、`GROUP BY`、`COUNT(列)`、`COALESCE` | 第三节、第四节、第六节 |
| 5 | `LEFT JOIN`、`GROUP BY`、`COUNT`、多键排序 | 第三节、第四节 |
| 6 | `WHERE` 加聚合、`ROUND`、`AVG` 忽略空值 | 第三节 |
| 7 | `GROUP BY` 加 `HAVING`、`ORDER BY DESC` | 第三节 |
| 8 | `GROUP BY` 加 `COUNT` 与 `SUM` | 第三节 |
| 9 | 两表内连接、`WHERE` 过滤单条 | 第四节 |
| 10 | 连接后 `DISTINCT` 去重 | 第四节 |
| 11 | 连接加 `WHERE` 条件再聚合 | 第三节、第四节 |
| 12 | 连接条件写在 `ON` 中、`LEFT JOIN` 保留父表行 | 第四节 |
| 13 | 相关子查询、与外层列关联 | 第五节 |
| 14 | `NOT EXISTS` 反连接 | 第五节 |
| 15 | `CASE` 表达式、按原列分组 | 第六节 |
| 16 | 三表连接、多个 `IS NULL` 条件 | 第二节、第四节 |
| 17 | `date_trunc`、按别名分组、半开区间过滤 | 第七节 |
| 18 | `interval` 比较、时间差 | 第七节 |
| 19 | `EXTRACT(EPOCH FROM interval)`、`ROUND` | 第七节 |
| 20 | `EXPLAIN ANALYZE`、`CREATE INDEX`、`ANALYZE`、扫描方式 | 第十节 |

---

## 十五、五分钟记忆卡

| 需要记住的内容 | 一句话说法 |
|---|---|
| 子句执行顺序 | 先 `FROM` 定来源，再 `WHERE` 逐行过滤，再 `GROUP BY` 分组，再 `HAVING` 按组过滤，再 `SELECT` 计算输出，再 `ORDER BY` 排序，最后 `LIMIT` 截断。 |
| 「没有子记录也要显示」 | 使用 `LEFT JOIN`，并且计数写成 `COUNT(右表列)`，不能写 `COUNT(*)`。 |
| 「全组为空要显示 0」 | 在 `SUM` 外层套 `COALESCE(SUM(列), 0)`。 |
| 「从未出现过的记录」 | 使用 `NOT EXISTS`，不使用 `NOT IN`。 |
| 「同一设备的同一批次只出现一次」 | 连接之后用 `DISTINCT` 按整行组合去重。 |
| 「按天统计」 | 先 `date_trunc('day', 时间列)::date`，再按该别名 `GROUP BY`。 |
| 「时间差换算成小时」 | `EXTRACT(EPOCH FROM (结束 - 开始)) / 3600`。 |
| 「时间段过滤不漏边界」 | 使用「大于等于起点、小于终点」的半开区间。 |
| 「索引为什么不总被选中」 | 优化器比较顺序读整表与随机读索引的估算代价，行数很少时全表扫描更便宜。 |
| 「字符串常量与标识符」 | 字符串用单引号，含大小写或空格的标识符用双引号。 |
