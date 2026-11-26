// 1. Clean up existing sample records if re-running
delete [SELECT Id FROM Appointment__c];
delete [SELECT Id FROM Contact WHERE Patient_ID__c LIKE 'PAT-%'];

// 2. Create 5 Sample Patients (Contacts)
List<Contact> patients = new List<Contact>{
    new Contact(FirstName='Maya', LastName='Patel', Email='maya.patel@example.com', Patient_ID__c='PAT-1001', Birthdate=Date.newInstance(1988, 5, 14)),
    new Contact(FirstName='Liam', LastName='OConnor', Email='liam.oconnor@example.com', Patient_ID__c='PAT-1002', Birthdate=Date.newInstance(1975, 11, 2)),
    new Contact(FirstName='Sofia', LastName='Martinez', Email='sofia.martinez@example.com', Patient_ID__c='PAT-1003', Birthdate=Date.newInstance(1992, 8, 23)),
    new Contact(FirstName='David', LastName='Kim', Email='david.kim@example.com', Patient_ID__c='PAT-1004', Birthdate=Date.newInstance(1964, 3, 19)),
    new Contact(FirstName='Elena', LastName='Rostova', Email='elena.rostova@example.com', Patient_ID__c='PAT-1005', Birthdate=Date.newInstance(1999, 1, 30))
};
insert patients;

// 3. Calculate upcoming weekday dates
Datetime within24Hours = System.now().addHours(18);
Date nextMon = Date.today().toStartOfWeek().addDays(8);
Date nextWed = nextMon.addDays(2);
Date nextFri = nextMon.addDays(4);

// 4. Create 7 Sample Appointments
List<Appointment__c> appts = new List<Appointment__c>{
    new Appointment__c(
        Contact__c = patients[0].Id,
        Appointment_Date_Time__c = Datetime.newInstance(nextMon, Time.newInstance(10, 0, 0, 0)),
        Department__c = 'Cardiology',
        Doctor__c = 'Dr. Sarah Jenkins',
        Status__c = 'Scheduled'
    ),
    new Appointment__c(
        Contact__c = patients[0].Id,
        Appointment_Date_Time__c = Datetime.newInstance(nextFri, Time.newInstance(14, 30, 0, 0)),
        Department__c = 'Dermatology',
        Doctor__c = 'Dr. Marcus Vance',
        Status__c = 'Scheduled'
    ),
    new Appointment__c(
        Contact__c = patients[1].Id,
        Appointment_Date_Time__c = within24Hours,
        Department__c = 'General Practice',
        Doctor__c = 'Dr. Priya Nair',
        Status__c = 'Scheduled'
    ),
    new Appointment__c(
        Contact__c = patients[2].Id,
        Appointment_Date_Time__c = Datetime.newInstance(nextWed, Time.newInstance(11, 0, 0, 0)),
        Department__c = 'Orthopedics',
        Doctor__c = 'Dr. Alan Grant',
        Status__c = 'Scheduled'
    ),
    new Appointment__c(
        Contact__c = patients[2].Id,
        Appointment_Date_Time__c = Datetime.newInstance(Date.today().addDays(-10), Time.newInstance(9, 30, 0, 0)),
        Department__c = 'General Practice',
        Doctor__c = 'Dr. Priya Nair',
        Status__c = 'Cancelled'
    ),
    new Appointment__c(
        Contact__c = patients[3].Id,
        Appointment_Date_Time__c = Datetime.newInstance(nextMon.addDays(7), Time.newInstance(15, 0, 0, 0)),
        Department__c = 'Cardiology',
        Doctor__c = 'Dr. Sarah Jenkins',
        Status__c = 'Rescheduled'
    ),
    new Appointment__c(
        Contact__c = patients[4].Id,
        Appointment_Date_Time__c = Datetime.newInstance(nextWed.addDays(7), Time.newInstance(9, 0, 0, 0)),
        Department__c = 'Pediatrics',
        Doctor__c = 'Dr. Emily Chen',
        Status__c = 'Scheduled'
    )
};
insert appts;
