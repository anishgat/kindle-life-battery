# Loaded after the existing math.awk. All times are fixed UTC+08 Singapore.
BEGIN {
    if (ymd !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ || now !~ /^[0-9]+$/) exit 1
    split(ymd,a,"-"); y=a[1]+0; m=a[2]+0; d=a[3]+0
    if (y<2026 || y>2037 || m<1 || m>12 || d<1) exit 1
    split("31 28 31 30 31 30 31 31 30 31 30 31",ml," ")
    if (y%4==0 && (y%100!=0 || y%400==0)) ml[2]=29
    if (d>ml[m]) exit 1
    midnight=(ordinal(y,m,d)-ordinal(1970,1,1))*86400-28800
    if (now<midnight || now>=midnight+86400) exit 1
    target=midnight+60
    if (target<=now) {
        target+=86400; d++
        if (d>ml[m]) {d=1; m++}
        if (m>12) {m=1; y++}
    }
    if (y>2037) exit 1
    printf "%.0f %04d-%02d-%02d\n",target,y,m,d
}
