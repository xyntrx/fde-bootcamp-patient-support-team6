// Sample data for Prescription__c and Prescription_Refill__c in UAT (orgfam-capstone-uat).
// Patients are existing Person Accounts; Prescribing_Provider__c references existing Doctor__c records.
// Run with: sf apex run --file scripts/apex/insert_prescription_sample_data.apex --target-org orgfam-capstone-uat

Id austenCole = '001WK00003168TrYAI';
Id johnDoe1 = '001WK00002ytYlTYAU';
Id johnDoe2 = '001g700001N6OTJAA3';

Id drMariaSantos = 'a04WK000005IZndYAG';   // Cardiology
Id drJamesPatel = 'a04WK000005IZpFYAW';    // Dermatology
Id drCarlosRivera = 'a04WK000005IZsTYAW';  // Oncology
Id drMichaelChen = 'a04WK000005IFNVYA4';   // Cardiology

List<Prescription__c> rx = new List<Prescription__c>{
    new Prescription__c(
        Patient__c = austenCole,
        Prescribing_Provider__c = drMariaSantos,
        Medication_Name__c = 'Metoprolol',
        Dosage__c = '50mg',
        Frequency__c = 'Twice daily',
        RxNorm_Code__c = '866924',
        Start_Date__c = Date.valueOf('2026-05-01'),
        Status__c = 'Active',
        Refills_Authorized__c = 6,
        Refills_Remaining__c = 4
    ),
    new Prescription__c(
        Patient__c = austenCole,
        Prescribing_Provider__c = drJamesPatel,
        Medication_Name__c = 'Isotretinoin',
        Dosage__c = '40mg',
        Frequency__c = 'Once daily',
        RxNorm_Code__c = '58827',
        Start_Date__c = Date.valueOf('2026-11-01'),
        End_Date__c = Date.valueOf('2027-05-01'),
        Status__c = 'Active',
        Refills_Authorized__c = 0,
        Refills_Remaining__c = 0
    ),
    new Prescription__c(
        Patient__c = johnDoe1,
        Prescribing_Provider__c = drCarlosRivera,
        Medication_Name__c = 'Tamoxifen',
        Dosage__c = '20mg',
        Frequency__c = 'Once daily',
        RxNorm_Code__c = '10324',
        Start_Date__c = Date.valueOf('2026-03-01'),
        Status__c = 'Active',
        Refills_Authorized__c = 11,
        Refills_Remaining__c = 8
    ),
    new Prescription__c(
        Patient__c = johnDoe2,
        Prescribing_Provider__c = drMichaelChen,
        Medication_Name__c = 'Lisinopril',
        Dosage__c = '5mg',
        Frequency__c = 'Once daily',
        RxNorm_Code__c = '314076',
        Start_Date__c = Date.valueOf('2026-01-01'),
        End_Date__c = Date.valueOf('2026-02-15'),
        Status__c = 'Discontinued',
        Refills_Authorized__c = 2,
        Refills_Remaining__c = 0
    )
};
insert rx;

List<Prescription_Refill__c> refills = new List<Prescription_Refill__c>{
    // Metoprolol (rx[0])
    new Prescription_Refill__c(
        Prescription__c = rx[0].Id,
        Fill_Date__c = Date.valueOf('2026-05-01'),
        Quantity_Dispensed__c = 60,
        Pharmacy__c = 'CVS Pharmacy Pasadena',
        Next_Refill_Due__c = Date.valueOf('2026-06-01'),
        Reminder_Sent__c = true,
        Status__c = 'Dispensed'
    ),
    new Prescription_Refill__c(
        Prescription__c = rx[0].Id,
        Fill_Date__c = Date.valueOf('2026-06-02'),
        Quantity_Dispensed__c = 60,
        Pharmacy__c = 'CVS Pharmacy Pasadena',
        Next_Refill_Due__c = Date.valueOf('2026-07-02'),
        Reminder_Sent__c = false,
        Status__c = 'Dispensed'
    ),
    // Isotretinoin (rx[1]) - single fill, no refills authorized
    new Prescription_Refill__c(
        Prescription__c = rx[1].Id,
        Fill_Date__c = Date.valueOf('2026-11-01'),
        Quantity_Dispensed__c = 30,
        Pharmacy__c = 'Rite Aid Pasadena',
        Reminder_Sent__c = false,
        Status__c = 'Dispensed'
    ),
    // Tamoxifen (rx[2])
    new Prescription_Refill__c(
        Prescription__c = rx[2].Id,
        Fill_Date__c = Date.valueOf('2026-03-01'),
        Quantity_Dispensed__c = 30,
        Pharmacy__c = 'Walgreens Downtown LA',
        Next_Refill_Due__c = Date.valueOf('2026-04-01'),
        Reminder_Sent__c = true,
        Status__c = 'Dispensed'
    ),
    new Prescription_Refill__c(
        Prescription__c = rx[2].Id,
        Fill_Date__c = Date.valueOf('2026-04-02'),
        Quantity_Dispensed__c = 30,
        Pharmacy__c = 'Walgreens Downtown LA',
        Next_Refill_Due__c = Date.valueOf('2026-05-02'),
        Reminder_Sent__c = false,
        Status__c = 'Dispensed'
    ),
    new Prescription_Refill__c(
        Prescription__c = rx[2].Id,
        Next_Refill_Due__c = Date.valueOf('2026-06-05'),
        Reminder_Sent__c = false,
        Status__c = 'Scheduled'
    )
    // Lisinopril (rx[3]) - discontinued before any fill, intentionally no refill records
};
insert refills;

System.debug('Inserted ' + rx.size() + ' Prescription__c and ' + refills.size() + ' Prescription_Refill__c records.');
