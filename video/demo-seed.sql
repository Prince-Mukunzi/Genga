BEGIN;
UPDATE spaces SET name='Personal' WHERE is_active=1;
UPDATE accounts SET initial_balance=0, name='MTN MoMo' WHERE id=2;
INSERT INTO accounts (id,name,icon_key,color,account_type,space_id,is_primary,initial_balance)
  SELECT 4,'Equity Bank','creditcard',4288883241,'equity',space_id,0,0 FROM accounts WHERE id=2;
DELETE FROM transactions;
INSERT INTO transactions (amount,type,category_id,account_id,date,note) VALUES
 (4500,0,30,2,strftime('%s','now','-1 hours'),'Lunch at Java House'),
 (1200,0,23,2,strftime('%s','now','-3 hours'),'Moto to town'),
 (28700,0,22,2,strftime('%s','now','-5 hours'),'Simba Supermarket'),
 (10000,0,25,3,strftime('%s','now','-7 hours'),'Cash power'),
 (850000,1,38,3,strftime('%s','now','-2 days'),'November salary'),
 (5000,0,26,2,strftime('%s','now','-3 days'),'Data bundle'),
 (120000,1,40,4,strftime('%s','now','-4 days'),'Design work');
UPDATE accounts SET initial_balance = CASE id WHEN 2 THEN 245800 WHEN 3 THEN 1380000 ELSE 520500 END
  - (SELECT COALESCE(SUM(CASE type WHEN 1 THEN amount ELSE -amount END),0) FROM transactions t WHERE t.account_id=accounts.id);
COMMIT;
