# Calendar arithmetic, independent of the Kindle's date -d implementation.
function ordinal(y,m,d,    n,i,ml) {
    n=365*(y-1)+int((y-1)/4)-int((y-1)/100)+int((y-1)/400)
    split("31 28 31 30 31 30 31 31 30 31 30 31",ml," ")
    if (y%4==0 && (y%100!=0 || y%400==0)) ml[2]=29
    for(i=1;i<m;i++) n+=ml[i]
    return n+d
}
function calculate(ymd,    a) {
    split(ymd,a,"-")
    days=ordinal(a[1]+0,a[2]+0,a[3]+0)-ordinal(2005,9,21)
    elapsed=100*days/(81.8*365.2425)
    remaining=1-elapsed/100
    if (remaining<0) remaining=0
    if (remaining>1) remaining=1
    percent=sprintf("%.2f%%",elapsed)
}
