/* cap input rows for the captured run */
options obs=100;

/* jenner-check: the repo's script is a SAS Viya Job Execution Service (JES)
   job. When run inside JES, &curruser and &targetuser are supplied by the
   JES prompt form (see JES_CloneGroups_generic/CloneGroups_generic.html in
   the repo, which POSTs curruser/targetuser fields), and _webout is a
   platform-provided fileref for the job's HTML response. Outside JES neither
   exists, so this autoexec supplies the same two macro variables the form
   would have submitted and points _webout at a plain relative file so the
   script's own FILE/PUT logic runs unmodified. */
%global curruser targetuser;
%let curruser = alice@example.com;
%let targetuser = bob@example.com;

/* jenner-check: BASE_URI is normally read from the Viya SERVICESBASEURL
   system option (%sysfunc(getoption(SERVICESBASEURL))) inside a live Viya
   session. Standing in for that here so the mock PUT/DELETE %put lines in
   the macros below resolve cleanly, exactly as they would report the real
   Viya endpoint URL on a live server. */
%let BASE_URI = https://viya.example.com;

filename _webout "./webout.html";
