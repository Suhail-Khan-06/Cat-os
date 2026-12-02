#!/usr/bin/env python3
"""Runs the app's real SQL (v1 -> v3 migrations, change-tracking triggers) in
Python's SQLite and checks the behaviour the sync layer relies on.

It reads the statements out of the Dart sources, so it checks what the app
ships, not a copy. It proves SQL semantics in *this* SQLite build; Android's
SQLite is older, so nothing newer than SQLite 3.9 features is used (no UPSERT,
no window functions). It does not run any Dart code.

Usage:  python3 tool/verify_sync_sql.py
"""
import re
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
db_src = (ROOT / "lib/core/db/app_database.dart").read_text()
sync_src = (ROOT / "lib/features/sync/sync_schema.dart").read_text()


def triple_strings(src):
    return re.findall(r"'''(.*?)'''", src, re.S)


def const_string(src, name):
    m = re.search(r"const String %s = (?:'''(.*?)'''|\"(.*?)\");" % re.escape(name), src, re.S)
    assert m, f"constant {name} not found"
    return m.group(1) if m.group(1) is not None else m.group(2)


def migration_sql(version):
    m = re.search(r"static Future<void> _v%d\(Database db\) async \{(.*?)\n  \}\n" % version, db_src, re.S)
    assert m, f"_v{version} not found"
    return m.group(1)


def v1_v2_statements():
    stmts = []
    for v in (1, 2):
        body = migration_sql(v)
        for m in re.finditer(r"db\.execute\(\s*(?:'''(.*?)'''|'([^']*)')\s*\)", body, re.S):
            stmts.append(m.group(1) or m.group(2))
    return stmts


NOW_MS = const_string(sync_src, "_nowMs")
TABLES = re.findall(r"'(\w+)',", sync_src[sync_src.index("kSyncedTables"):sync_src.index("];", sync_src.index("kSyncedTables"))])
BODY_TMPL = re.search(r"String body\(String op, String ref\) => '''(.*?)''';", sync_src, re.S).group(1)
GUARD = re.search(r'const guard = "(.*?)";', sync_src).group(1)
SEED_TMPL = re.search(r"String seedOutboxFor\(String table\) => '''(.*?)''';", sync_src, re.S).group(1)


def body(table, op, ref):
    return (BODY_TMPL.replace("$_nowMs", NOW_MS).replace("$table", table)
            .replace("$ref", ref).replace("$op", op).replace("'$op'", f"'{op}'"))


def triggers_for(table):
    return [
        f"CREATE TRIGGER sync_{table}_ai AFTER INSERT ON {table} {GUARD} BEGIN {body(table,'u','NEW')} END",
        f"CREATE TRIGGER sync_{table}_au AFTER UPDATE ON {table} {GUARD} BEGIN {body(table,'u','NEW')} END",
        f"CREATE TRIGGER sync_{table}_ad AFTER DELETE ON {table} {GUARD} BEGIN {body(table,'d','OLD')} END",
    ]


def seed_for(table):
    return SEED_TMPL.replace("$table", table)


def v3(db):
    db.execute(const_string(sync_src, "kCreateOutbox"))
    db.execute(const_string(sync_src, "kCreateMeta"))
    db.execute(const_string(sync_src, "kSeedMeta"))
    for t in TABLES:
        for sql in triggers_for(t):
            db.execute(sql)
        db.execute(seed_for(t))


checks = []


def check(name, ok):
    checks.append((name, bool(ok)))
    print(("PASS  " if ok else "FAIL  ") + name)


def outbox(db):
    return {(r[0], r[1]): (r[2], r[3], r[4]) for r in db.execute("SELECT tbl,id,op,ts,rev FROM sync_outbox")}


def new_db_v2_with_data():
    db = sqlite3.connect(":memory:")
    for s in v1_v2_statements():
        db.execute(s)
    db.execute("INSERT INTO study_sessions VALUES ('s1','qa',1000,2000,1,NULL,1000,1500)")
    db.execute("INSERT INTO tasks VALUES ('t1','Do x','2026-12-01',0,NULL,10,20)")
    db.execute("INSERT INTO topic_progress VALUES ('qa.number_systems',1,'2026-12-01','2026-12-02',5,6)")
    return db


def main():
    check("sync tables parsed", TABLES == ["study_sessions", "recurring_tasks", "tasks", "mock_tests", "topic_progress"])

    # 1. upgrade from v2 queues existing data once, with its own updated_at
    db = new_db_v2_with_data()
    v3(db)
    ob = outbox(db)
    check("upgrade seeds existing rows (3)", len(ob) == 3)
    check("seed keeps updated_at as ts", ob[("study_sessions", "s1")][:2] == ("u", 1500))

    # 2. insert / update / delete are tracked
    db.execute("DELETE FROM sync_outbox")
    db.execute("INSERT INTO study_sessions VALUES ('s2','varc',1,2,1,'n',1,7)")
    check("insert queues 'u'", outbox(db).get(("study_sessions", "s2"), (None,))[0] == "u")
    db.execute("DELETE FROM sync_outbox")
    db.execute("UPDATE study_sessions SET note='x', updated_at=99 WHERE id='s2'")
    check("update queues 'u'", outbox(db).get(("study_sessions", "s2"), (None,))[0] == "u")
    db.execute("DELETE FROM sync_outbox")
    db.execute("DELETE FROM study_sessions WHERE id='s2'")
    e = outbox(db).get(("study_sessions", "s2"))
    check("delete queues 'd'", e is not None and e[0] == "d")
    ts = db.execute("SELECT ts FROM sync_outbox WHERE id='s2'").fetchone()[0]
    check("delete timestamp is epoch milliseconds", 1_700_000_000_000 < ts < 4_000_000_000_000)

    # 3. repeated changes collapse into one entry and bump rev
    db.execute("DELETE FROM sync_outbox")
    db.execute("INSERT INTO tasks VALUES ('t2','a','2026-12-02',0,NULL,1,1)")
    db.execute("UPDATE tasks SET done=1, updated_at=2 WHERE id='t2'")
    db.execute("UPDATE tasks SET done=0, updated_at=3 WHERE id='t2'")
    rows = db.execute("SELECT op, rev FROM sync_outbox WHERE tbl='tasks' AND id='t2'").fetchall()
    check("one entry per record", len(rows) == 1)
    check("rev counts rewrites (3)", rows[0][1] == 3)

    # 4. delete then Undo (INSERT OR REPLACE re-insert) ends as 'u'
    db.execute("DELETE FROM sync_outbox")
    db.execute("DELETE FROM tasks WHERE id='t2'")
    db.execute("INSERT OR REPLACE INTO tasks VALUES ('t2','a','2026-12-02',0,NULL,1,3)")
    check("delete + undo collapses to 'u'", outbox(db)[("tasks", "t2")][0] == "u")

    # 5. applying flag switches triggers off
    db.execute("DELETE FROM sync_outbox")
    db.execute("UPDATE sync_meta SET v='1' WHERE k='applying'")
    db.execute("INSERT INTO mock_tests VALUES ('m1','Mock 1','2026-12-01',90,99,30,30,30,'',NULL,1,1)")
    db.execute("UPDATE tasks SET done=1 WHERE id='t2'")
    db.execute("DELETE FROM topic_progress")
    check("applying=1 suppresses tracking", len(outbox(db)) == 0)
    db.execute("UPDATE sync_meta SET v='0' WHERE k='applying'")
    db.execute("INSERT INTO mock_tests VALUES ('m2','Mock 2','2026-12-02',91,99,30,30,31,'',NULL,1,1)")
    check("applying=0 tracks again", ("mock_tests", "m2") in outbox(db))

    # 6. a push-in-flight change is not lost: clear only when rev unchanged
    db = new_db_v2_with_data(); v3(db)
    rev_read = db.execute("SELECT rev FROM sync_outbox WHERE id='s1'").fetchone()[0]
    db.execute("UPDATE study_sessions SET note='edited', updated_at=2000 WHERE id='s1'")  # during push
    db.execute("DELETE FROM sync_outbox WHERE tbl='study_sessions' AND id='s1' AND rev=?", (rev_read,))
    check("entry changed during push survives clearing", ("study_sessions", "s1") in outbox(db))

    # 7. fresh install runs v1..v3 and matches the upgraded schema
    fresh = sqlite3.connect(":memory:")
    for s in v1_v2_statements():
        fresh.execute(s)
    v3(fresh)
    up = new_db_v2_with_data(); v3(up)
    names = lambda d: sorted(r[0] for r in d.execute("SELECT name FROM sqlite_master WHERE type IN ('table','trigger','index')"))
    check("fresh install schema == upgraded schema", names(fresh) == names(up))
    check("15 sync triggers exist", len([n for n in names(fresh) if n.startswith("sync_") and n.endswith(("_ai", "_au", "_ad"))]) == 15)

    # 8. unique recurring (recurring_id, day) still enforced
    try:
        fresh.execute("INSERT INTO tasks VALUES ('a','t','2026-12-01',0,'r1',1,1)")
        fresh.execute("INSERT INTO tasks VALUES ('b','t','2026-12-01',0,'r1',1,1)")
        check("unique (recurring_id, day) still enforced", False)
    except sqlite3.IntegrityError:
        check("unique (recurring_id, day) still enforced", True)

    # 9. wipe (as written in app_database.dart) leaves nothing pending
    up.execute("UPDATE sync_meta SET v='1' WHERE k='applying'")
    for t in TABLES:
        up.execute(f"DELETE FROM {t}")
    up.execute("DELETE FROM sync_outbox")
    up.execute("UPDATE sync_meta SET v='0' WHERE k='applying'")
    check("wipe leaves empty outbox and triggers re-armed",
          up.execute("SELECT COUNT(*) FROM sync_outbox").fetchone()[0] == 0
          and up.execute("SELECT v FROM sync_meta WHERE k='applying'").fetchone()[0] == "0")

    failed = [n for n, ok in checks if not ok]
    print(f"\n{len(checks) - len(failed)}/{len(checks)} checks passed (SQLite {sqlite3.sqlite_version})")
    sys.exit(1 if failed else 0)


main()
