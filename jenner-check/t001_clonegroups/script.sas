*  Declare input parameter;
%global curruser targetuser;

*  Write the custom HTML to _webout;

data _null_;
file _webout;
put '<!DOCTYPE html>';
put '<html>';
put '<head><title>Clone User Groups</title></head>';
put '<body>';
put "<h1>Result of clone user groups process</h1>";
put "<h4>Source user entered: %sysfunc(htmlencode(&curruser)) - Target user entered: %sysfunc(htmlencode(&targetuser))</h4>";
put '</body>';
put '</html>';
run;

/* --- jenner-check substitution: the original script obtains this data via
   PROC HTTP against a live Viya microservices URL (&BASE_URI./identities/users),
   parsed with LIBNAME ... JSON. There is no live Viya server to call here, so
   this bundle inlines a small mock of the flattened users_j.items JSON shape
   (id/name columns) as DATALINES. Everything below this point -- the WHERE/LIKE
   filtering, the SQL joins, the macro-driven add/delete loop, the HTML report
   construction -- is the repo's own logic, unmodified. */
data work.users_j_items (keep=id name);
  length id $ 60 name $ 60;
  input id $ name $;
  datalines;
alice@example.com Alice_Anderson
bob@example.com Bob_Brown
carol@example.com Carol_Clarke
;
run;

data viya_users_curr (keep=id name);
  set work.users_j_items;
  where lowcase(id) like lowcase("%%&curruser%");
run;

data _null_ ;
  if 0 then set viya_users_curr nobs=n;
  call symputx('nrows',n);
  stop;
run;

%if %upcase(&nrows)>0 %then
%do;
  ods html body="./webout_report.html" ;
  proc print data=viya_users_curr noobs label style(table)={just=l};
	  var id name ;
	  label id='Source ID'
	        name='Source Name';
  run;
  ods html close;
  %end;
%else
%do;
  data _null_;
    file _webout;
    put '<!DOCTYPE html>';
    put '<html>';
    put '<body>';
    put "<h4>There are no details for user: %sysfunc(htmlencode(&curruser))</h4>";
    put '</body>';
    put '</html>';
  run;
%end;

data viya_users_target (keep=id name);
  set work.users_j_items;
  where lowcase(id) like lowcase("%%&targetuser%");
run;

data _null_ ;
  if 0 then set viya_users_target nobs=n;
  call symputx('nrows',n);
  stop;
run;

%if %upcase(&nrows)>0 %then
%do;
  ods html body="./webout_report.html" ;
  proc print data=viya_users_target noobs label style(table)={just=l};
    var id name ;
    label id='Target ID'
          name='Target Name';
  run;
  ods html close;
%end;
%else
%do;
  data _null_;
    file _webout;
    put '<!DOCTYPE html>';
    put '<html>';
    put '<body>';
    put "<h4>There are no details for user: %sysfunc(htmlencode(&targetuser))</h4>";
    put '</body>';
    put '</html>';
  run;
%end;

/* --- jenner-check substitution: the original script calls PROC HTTP against
   &BASE_URI./identities/users/&curruser/memberships and
   &BASE_URI./identities/users/&targetuser/memberships (parsed via LIBNAME JSON)
   to get each user's current group memberships. Mocked here as DATALINES with
   the same flattened id shape the repo's JSON libname would produce. */
data work.groups_c_items (keep=id) ;
   length id $ 40;
   input id $;
   datalines;
OTRCIS_ADMIN
OTRCIS_READER
OTRCIS_WRITER
OTHER_GROUP
;
run;

data work.groups_t_items (keep=id) ;
   length id $ 40;
   input id $;
   datalines;
OTRCIS_ADMIN
OTHER_GROUP2
;
run;

* Select groups only on source ID, that target doesn't already have and 
  only match the site-specific OTRCIS_ pattern used in this repo;
PROC SQL NOPRINT;
  CREATE TABLE work.groups_to_add_to_target_user AS
  SELECT     current.id
  FROM       work.groups_c_items current
  LEFT JOIN  work.groups_t_items target
  ON         current.id = target.id
  WHERE      target.id is NULL AND 
             current.id like 'OTRCIS_%'
  ORDER BY   current.id ;
QUIT ;

* Select groups only on source ID, that target needs removing and 
  only beging with OTRCIS_;
PROC SQL NOPRINT;
  CREATE TABLE work.groups_to_del_from_target_user AS
  SELECT     target.id
  FROM       work.groups_c_items current
  RIGHT JOIN work.groups_t_items target
  ON         current.id = target.id
  WHERE      current.id is NULL AND 
             target.id like 'OTRCIS_%'
  ORDER BY   target.id ;
QUIT ;

%macro add_user_to_groups(group);
  %put NOTE: [jenner-check mock] would PUT &BASE_URI./identities/groups/&group./userMembers/&targetuser.;
%mend;

/* loop through each record to get groups then add to user to it */
data _null_;
  set work.groups_to_add_to_target_user ;
  call execute ('%nrstr(%add_user_to_groups('||strip(id)||'));');
run;

data _null_ ;
  if 0 then set work.groups_to_add_to_target_user nobs=n;
  call symputx('nrows',n);
  stop;
run;

data _null_;
    file _webout;
    put '<!DOCTYPE html>';
    put '<html>';
    put '<body>';
    put "<h4>There were: %sysfunc(htmlencode(&nrows)) groups added to userid: %sysfunc(htmlencode(&targetuser))</h4>";
    put '</body>';
    put '</html>';
  run;
  
%if %upcase(&nrows)>0 %then
%do;
  ods html body="./webout_report.html" ;
  * Display simple report to show which groups were copied;
  proc print data=work.groups_to_add_to_target_user noobs label style(table)={just=l};
	var id ;
	label id='Group ID Copied';
  run;
  ods html close;
%end;

* Delete groups;
%macro del_user_from_groups(group);
  %put NOTE: [jenner-check mock] would DELETE &BASE_URI./identities/groups/&group./userMembers/&targetuser.;
%mend;

/* loop through each record to get groups then add to user to it */
data _null_;
  set work.groups_to_del_from_target_user ;
  call execute ('%nrstr(%del_user_from_groups('||strip(id)||'));');
run;

data _null_ ;
  if 0 then set work.groups_to_del_from_target_user nobs=n;
  call symputx('nrows',n);
  stop;
run;

data _null_;
    file _webout;
    put '<!DOCTYPE html>';
    put '<html>';
    put '<body>';
    put "<h4>There were: %sysfunc(htmlencode(&nrows)) groups deleted from userid: %sysfunc(htmlencode(&targetuser))</h4>";
    put '</body>';
    put '</html>';
  run;
  
%if %upcase(&nrows)>0 %then
%do;
  ods html body="./webout_report.html" ;
  * Display simple report to show which groups were deleted;
  proc print data=work.groups_to_del_from_target_user noobs label style(table)={just=l};
	var id ;
	label id='Group ID Deleted';
  run;
  ods html close;
%end;
