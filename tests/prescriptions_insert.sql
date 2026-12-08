INSERT INTO `ehc-czaratin-74d72c.prescriptions.prescription`
  (`Prescription ID`, `Medication Name`, `Patient ID`, `Patient First Name`, `Patient Last Name`,
   `Patient Email`, `Start Date`, `Status`,
   `Refills Authorized`, `Refills Remaining`, `Prescribing Provider Name`)
VALUES
  ('RX-AT-001', 'Atorvastatin', '001WK0000316D8aYAE', 'Ashish', 'Tyagi', 'ashish.tyagi@salesforce.com', '2026-10-15', 'Active', 6, 3, 'Dr. David Kim'),
  ('RX-ME-001', 'Metformin', '001WK0000316D8aYAE', 'Ashish', 'Tyagi', 'ashish.tyagi@salesforce.com', '2026-09-01', 'Active', 5, 5, 'Dr. Sarah Chen'),
  ('RX-AM-001', 'Amlodipine', '001WK0000316D8aYAE', 'Ashish', 'Tyagi', 'ashish.tyagi@salesforce.com', '2026-06-01', 'Expired', 3, 0, 'Dr. Maria Santos'),
  ('RX-LI-002', 'Lisinopril', 'PAT-200001', 'Austen', 'Cole', 'austem.cole@salesforce.com', '2026-08-01', 'Active', 6, 4, 'Dr. David Kim'),
  ('RX-SE-002', 'Sertraline', 'PAT-200001', 'Austen', 'Cole', 'austem.cole@salesforce.com', '2026-07-15', 'Active', 3, 2, 'Dr. Emily Johnson'),
  ('RX-OM-002', 'Omeprazole', 'PAT-200001', 'Austen', 'Cole', 'austem.cole@salesforce.com', '2026-11-01', 'Active', 6, 6, 'Dr. Sarah Chen'),
  ('RX-PR-002', 'Prednisone', 'PAT-200001', 'Austen', 'Cole', 'austem.cole@salesforce.com', '2026-04-01', 'Expired', 1, 0, 'Dr. James Patel'),
  ('RX-TR-003', 'Tretinoin', 'PAT-300001', 'Cornel', 'Zaratin', 'czaratin@salesforce.com', '2026-09-15', 'Active', 6, 5, 'Dr. Emily Johnson'),
  ('RX-DO-003', 'Doxycycline', 'PAT-300001', 'Cornel', 'Zaratin', 'czaratin@salesforce.com', '2026-05-01', 'Expired', 1, 0, 'Dr. James Patel'),
  ('RX-LE-003', 'Levothyroxine', 'PAT-300001', 'Cornel', 'Zaratin', 'czaratin@salesforce.com', '2026-10-01', 'Active', 3, 3, 'Dr. Maria Santos'),
  ('RX-AX-004', 'Amoxicillin', 'PAT-400001', 'Ciprian', 'Ibeanu', 'cibeanu@salesforce.com', '2026-03-01', 'Expired', 1, 0, 'Dr. Priya Nair'),
  ('RX-IB-004', 'Ibuprofen', 'PAT-400001', 'Ciprian', 'Ibeanu', 'cibeanu@salesforce.com', '2026-11-15', 'Active', 2, 2, 'Dr. Linda Park'),
  ('RX-CE-004', 'Cetirizine', 'PAT-400001', 'Ciprian', 'Ibeanu', 'cibeanu@salesforce.com', '2026-08-20', 'Active', 6, 4, 'Dr. Emily Johnson'),
  ('RX-MT-004', 'Metoprolol', 'PAT-400001', 'Ciprian', 'Ibeanu', 'cibeanu@salesforce.com', '2026-07-01', 'Active', 3, 1, 'Dr. David Kim'),
  ('RX-PA-004', 'Pantoprazole', 'PAT-400001', 'Ciprian', 'Ibeanu', 'cibeanu@salesforce.com', '2026-09-10', 'Inactive', 2, 0, 'Dr. Sarah Chen');