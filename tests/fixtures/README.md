# Test fixtures

`gcd_pass/` holds reports and logs from a real run of `designs/gcd`, trimmed to
the lines the verdict parser reads. Host names, user names and install paths
are replaced. `out/gcd.dspf` is synthetic: the same line format, with invented
values. `out/gcd.gds` is a 2 kB placeholder of zeros, there so the oa verdict
can see a file. Nothing here comes from a PDK.
