#!/usr/bin/env python3

import redis

r = redis.Redis(host="localhost", port=8080, db=0, protocol=2)

print("CONNECTED!")


# Test setting a value works
r.set("testkey1", "testvalue1")
assert r.get("testkey1") == b"testvalue1"
print("Test1 OK")

# Test overwriting a value works
r.set("testkey1", "testvalue2")
assert r.get("testkey1") == b"testvalue2"
print("Test2 OK")

# Test setting a new value does not destroy older values
for i in range(10):
    r.set(f"auto-testkey-{i}", f"{i}")

for i in range(10):
    assert r.get(f"auto-testkey-{i}") == f"{i}".encode()
print("Test3 OK")


# Test getting missing values
assert r.get("missing-key") == None
print("Test4 OK")


# Test integer values
r.set("int-value-1", 99)
assert r.get("int-value-1") == b"99"
print("Test5 OK")


r.delete("int-value-1")
assert r.get("int-value-1") == None
print("Test6 OK")


r.flushdb()

for i in range(10):
    assert r.get(f"auto-testkey-{i}") == None
print("Test7 OK")


r.set("testkey1", "testvalue1")

r.close()

## Test across connections
r2 = redis.Redis(host="localhost", port=8080, db=0, protocol=2)


assert r2.get("testkey1") == b"testvalue1"
print("Test8 OK")