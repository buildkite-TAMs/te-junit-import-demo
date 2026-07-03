"""Trivial code under test — a Celsius/Fahrenheit converter.

There is nothing special about this module. The whole point of the JUnit import
path is that Test Engine does not care what produced the results — any tool that
can emit a JUnit XML report can feed Test Engine.
"""


def c_to_f(celsius):
    return celsius * 9 / 5 + 32


def f_to_c(fahrenheit):
    return (fahrenheit - 32) * 5 / 9
