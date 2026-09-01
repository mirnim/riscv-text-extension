import numpy as np

n = 1_000_000

# Slowly varying temperature-like signal
x = 2000 + 100 * np.sin(np.arange(n) * 0.001)
x.astype(np.int16).tofile("temperature.bin")

# Noisy sensor
x = 2000 + 100 * np.sin(np.arange(n) * 0.001) + np.random.normal(0, 10, n)
x.astype(np.int16).tofile("noisy_sensor.bin")

# Random data — worst case for many compressors
x = np.random.randint(-32768, 32768, n, dtype=np.int16)
x.tofile("random.bin")

# Ramp/trend — very compressible with delta/FIRE
x = (1000 + np.arange(n) // 100).astype(np.int16)
x.tofile("ramp.bin")