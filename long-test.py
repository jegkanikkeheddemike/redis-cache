#!/usr/bin/env python3

import redis

r = redis.Redis(host="localhost", protocol=2)



N = 100000
for i in range(N):
    r.set(f"SOME KEY-{i}","SOME VALUE");
    if i % 100 == 0:
        print(f"{i} / {N}")
