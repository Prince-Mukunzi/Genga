BEGIN;
INSERT INTO billers (kind,name,number) VALUES ('meter','Home meter','04000123456');
INSERT INTO transactions (amount,type,category_id,account_id,date,note,recurrence) VALUES
 (180000,0,24,3,strftime('%s','2026-11-05 09:00'),'House rent','monthly'),
 (25000,0,26,2,strftime('%s','2026-11-08 09:00'),'Home internet','monthly'),
 (12000,0,34,2,strftime('%s','2026-11-12 09:00'),'TV subscription','monthly'),
 (850000,1,38,3,strftime('%s','2026-11-28 09:00'),'Salary','monthly'),
 (10000,0,35,2,strftime('%s','2026-11-27 09:00'),'Weekly savings','weekly');
COMMIT;
