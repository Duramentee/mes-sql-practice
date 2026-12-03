# 在 macOS 上使用（OrbStack）

> 适用环境：macOS 上的 OrbStack，包含它提供的 Linux 机器与容器运行时。
> 目标：十分钟之内把练习库跑起来，之后每天只用一两条命令。

---

## 一、三种方式的选择

| 方式 | 数据库跑在哪里 | 需要单独安装 psql 客户端吗 | 适合的情形 |
|---|---|---|---|
| 容器（推荐） | OrbStack 的容器运行时 | 不需要，通过 `docker exec` 使用容器内的 psql | 尽快开始做题，环境用完即弃 |
| OrbStack 的 Linux 机器 | Linux 机器内安装的 PostgreSQL 服务 | 不需要，机器内自带 | 想同时练习 Linux 服务管理 |
| 原生 Homebrew | macOS 本机 | 需要 | 不想启动容器，接受在本机安装服务 |

三种方式操作的是同一个 `schema.sql`，题目与判定标准完全相同，切换方式时只需要重新导入一次脚本。

---

## 二、方式一：容器（推荐）

### 2.1 前置检查

| 检查项 | 命令 | 通过标准 |
|---|---|---|
| OrbStack 是否在运行 | `docker version` | 同时输出 `Client` 与 `Server` 两段，`Server` 部分的引擎是 OrbStack |
| 当前使用哪个 Docker 上下文 | `docker context ls` | 当前上下文指向 `orbstack` |
| 已有容器中是否重名 | `docker ps -a --filter name=mes-sql` | 输出为空 |

如果 `docker` 命令报「找不到命令」，先启动 OrbStack 应用，再在终端重新执行；如果报「Cannot connect to the Docker daemon」，执行 `docker context use orbstack`。

### 2.2 启动与导入

```bash
docker run -d --name mes-sql -e POSTGRES_PASSWORD=postgres -p 5433:5432 -v mes-sql-data:/var/lib/postgresql/data postgres:16
docker exec -i mes-sql psql -U postgres < schema.sql
docker exec -it mes-sql psql -U postgres
```

| 命令 | 参数的作用 |
|---|---|
| `docker run -d` | 在后台运行容器 |
| `--name mes-sql` | 容器名，后续所有命令都用这个名字定位容器 |
| `-e POSTGRES_PASSWORD=postgres` | 指定 `postgres` 角色的密码；容器方式下数据库只在本机使用，示例密码即可 |
| `-p 5433:5432` | 把宿主机的 5433 端口映射到容器的 5432，避开本机可能已被占用的 5432 |
| `-v mes-sql-data:/var/lib/postgresql/data` | 数据保存在命名卷中，删除容器不会丢数据 |
| `-U postgres` | 以 `postgres` 角色连接；容器内建库与建表都由它完成，因此不会出现权限不一致的问题 |

第二条命令的 `<` 由 macOS 的 shell 处理，必须在 `schema.sql` 所在目录执行。第三条命令进入交互式终端，提示符为 `postgres=#`。

### 2.3 验证导入结果

```sql
SELECT (SELECT count(*) FROM equipment)  AS equipment,
       (SELECT count(*) FROM work_order) AS work_order,
       (SELECT count(*) FROM lot)        AS lot,
       (SELECT count(*) FROM lot_step)   AS lot_step,
       (SELECT count(*) FROM lot_event)  AS lot_event;
```

预期结果为 `6 / 8 / 20 / 48 / 20000`。任意一项不符时，重新执行一次第二条命令，`schema.sql` 开头的 `DROP TABLE IF EXISTS` 会先清理旧表。

---

## 三、方式二：OrbStack 的 Linux 机器

这种方式下数据库服务运行在 Linux 机器内，与 WSL 里的用法一致，好处是可以顺带练习服务管理与包管理。

| 步骤 | 命令 | 说明 |
|---:|---|---|
| 1 | `orb` | 在默认 Linux 机器中打开 shell；如果提示机器不存在，先执行 `orb create ubuntu` |
| 2 | `sudo apt update && sudo apt install -y postgresql` | 安装 PostgreSQL 服务端与客户端 |
| 3 | `sudo service postgresql start` | 启动服务，`pg_lsclusters` 中 `Status` 变为 `online` |
| 4 | `sudo -u postgres psql -c "CREATE ROLE $(whoami) LOGIN SUPERUSER;"` | 创建一个与当前 Linux 用户同名的角色，避免本地连接时报「角色不存在」 |
| 5 | `createdb mes_practice` | 以当前用户创建数据库并成为属主 |
| 6 | `git clone <本仓库地址> ~/mes-sql-practice && cd ~/mes-sql-practice` | 机器内直接克隆仓库，不需要在宿主机与虚拟机之间拷贝文件 |
| 7 | `psql -d mes_practice -f schema.sql` | 导入建表脚本 |
| 8 | `psql -d mes_practice` | 进入交互式终端 |

数据保存在这台机器里，机器不删除就一直存在。`orb stop` 停止机器，`orb start` 重新启动；机器停止之后 PostgreSQL 服务需要重新启动一次（第 3 步）。

`createdb` 与 `psql -f schema.sql` 必须由同一个角色执行，否则查询时报 `ERROR: permission denied for table equipment`。出现这条报错时，按根目录 `README.md` 第 2.2 节的三种处理方式之一解决。

---

## 四、方式三：原生 Homebrew

```bash
brew install postgresql@16
brew services start postgresql@16
createdb mes_practice
psql -d mes_practice -f schema.sql
psql -d mes_practice
```

`brew services start` 会把服务注册为登录时自动启动，与 OrbStack 无关。如果本机已经装过其他版本的 PostgreSQL，`createdb` 与 `psql` 需要来自同一个版本，否则会连到不同的实例上。

---

## 五、只安装 psql 客户端

`docker exec` 的方式不需要客户端，但如果希望在宿主机直接连接容器里的数据库，需要安装 `psql`：

| 目的 | 命令 | 说明 |
|---|---|---|
| 只装客户端 | `brew install libpq` | 安装后需要把 `$(brew --prefix libpq)/bin` 加入 `PATH` |
| 连同服务端一起装 | `brew install postgresql@16` | 命令会直接出现在 `PATH` 中 |
| 连接到容器 | `psql -h localhost -p 5433 -U postgres -d postgres` | 端口与 `-p` 映射一致，密码为启动容器时指定的 `postgres` |

---

## 六、每天的工作流

| 目的 | 命令 |
|---|---|
| 启动数据库容器 | `docker start mes-sql` |
| 停止数据库容器 | `docker stop mes-sql` |
| 查看容器状态 | `docker ps --filter name=mes-sql` |
| 执行当天的题目文件 | `docker exec -i mes-sql psql -U postgres < day1-1-5.sql` |
| 进入交互式终端 | `docker exec -it mes-sql psql -U postgres` |
| 备份数据卷 | `docker run --rm -v mes-sql-data:/data -v "$PWD":/backup alpine tar czf /backup/mes-sql-data.tgz -C /data .` |
| 删除容器与数据卷（重置） | `docker rm -f mes-sql && docker volume rm mes-sql-data` |

容器方式下，OrbStack 退出时容器会停止；重新打开 OrbStack 之后执行 `docker start mes-sql` 即可恢复，数据仍在卷中。

---

## 七、常见问题

| 现象 | 原因 | 处理 |
|---|---|---|
| `Cannot connect to the Docker daemon` | OrbStack 没有启动，或当前 Docker 上下文不是 `orbstack` | 启动 OrbStack，然后执行 `docker context use orbstack` |
| `port is already allocated` | 宿主机 5433 已被占用 | 换一个端口，例如把 `-p 5433:5432` 改为 `-p 5434:5432`，并同步修改后续连接命令 |
| `psql: command not found` | 宿主机没有安装客户端 | 改用 `docker exec`，或按第五节安装 |
| 容器删除后数据消失 | 启动时没有挂载命名卷 | 重新启动容器时补上 `-v mes-sql-data:/var/lib/postgresql/data` |
| `permission denied for table equipment` | 建表角色与登录角色不一致 | 用 `-U postgres` 连接，或按 `README.md` 第 2.2 节授权 |
| `role "xxx" does not exist` | 登录角色在数据库里不存在 | 用 `-U postgres` 连接，或创建同名角色 |
| Apple Silicon 机器上能否运行 | 官方 `postgres:16` 提供 arm64 镜像 | 不需要加 `--platform` 参数 |
| 中文在终端显示为乱码 | 终端编码不是 UTF-8 | macOS 终端默认 UTF-8；如果通过其他终端软件连接，先确认其编码设置 |
| 执行 `.sql` 文件时中文注释报错 | 文件被转成了非 UTF-8 编码 | 确认编辑器以 UTF-8 保存，`schema.sql` 使用 UTF-8 无 BOM |

---

## 八、与 Linux、WSL 用法的差异

| 项目 | Linux 或 WSL（本机 PostgreSQL） | macOS + OrbStack（容器） |
|---|---|---|
| 启动数据库 | `sudo service postgresql start` | `docker start mes-sql` |
| 登录角色 | 当前系统用户，需要保证是表的所有者 | `postgres`，建表与查询用同一个角色，没有权限不一致问题 |
| 数据位置 | 发行版的文件系统 | 命名卷 `mes-sql-data` |
| 关闭电脑之后 | 发行版被回收，服务随之停止 | 容器随 OrbStack 停止，重启后执行 `docker start` |
| 数据是否可以随时丢弃 | 不可以，重建需要重新导入脚本 | 可以，`docker rm -f` 加 `docker volume rm` 之后重新导入即可 |
| 执行脚本的写法 | `psql -d mes_practice -f schema.sql` | `docker exec -i mes-sql psql -U postgres < schema.sql` |
