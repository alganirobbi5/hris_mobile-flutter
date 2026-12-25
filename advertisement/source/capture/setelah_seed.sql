-- Melengkapi data contoh yang tidak punya layar pengisian di alur seed.
INSERT INTO employee_designations (title,status,created_by,create_date,modified_by,modified_date,company_id,is_bod) VALUES ('Head HRD',1,'Admin',NOW(),'',NOW(),2,0);
UPDATE employees SET designation_id=LAST_INSERT_ID(), gender='Female', mobile_no='081200000010',
  division_id=(SELECT id FROM divisions WHERE company_id=2 AND name='HRD & Umum'),
  department_id=(SELECT id FROM departments WHERE name='Rekrutmen' LIMIT 1) WHERE id=1;
UPDATE divisions SET head_employee_id=1 WHERE company_id=2 AND name='HRD & Umum';
