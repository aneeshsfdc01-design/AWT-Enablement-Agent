Schema.SObjectType kavType = Schema.getGlobalDescribe().get('Knowledge__kav');
if (kavType == null) {
    throw new IllegalArgumentException('Knowledge__kav is not enabled in this org. Enable Salesforce Knowledge in Setup -> Knowledge Settings first.');
}

Map<String, Schema.SObjectField> fieldMap = kavType.getDescribe().fields.getMap();

String bodyFieldApiName = null;
List<String> preferredFields = new List<String>{ 'answer__c', 'content__c', 'body__c', 'details__c', 'description__c' };
for (String candidate : preferredFields) {
    if (fieldMap.containsKey(candidate) && fieldMap.get(candidate).getDescribe().isCreateable()) {
        bodyFieldApiName = fieldMap.get(candidate).getDescribe().getName();
        break;
    }
}
if (bodyFieldApiName == null) {
    for (String fName : fieldMap.keySet()) {
        Schema.DescribeFieldResult dfr = fieldMap.get(fName).getDescribe();
        if (dfr.isCustom() && dfr.isCreateable() && dfr.getType() == Schema.DisplayType.TEXTAREA) {
            bodyFieldApiName = dfr.getName();
            break;
        }
    }
}

List<String> titles = new List<String>{
    'Clinic Hours',
    'Rescheduling and Cancellation Policy',
    'Before Your Visit'
};

List<String> urlNames = new List<String>{
    'Ascend-Clinic-Hours',
    'Ascend-Rescheduling-And-Cancellation-Policy',
    'Ascend-Before-Your-Visit'
};

List<String> summaries = new List<String>{
    'Operating days, hours, and standard appointment slot intervals for Ascend Clinics.',
    'Rules, 30-day booking window, and 24-hour notice policy for rescheduling or cancelling appointments.',
    'Arrival timing, required documents, and intake instructions before an appointment.'
};

List<String> bodies = new List<String>{
    '<p>Ascend Clinics is open Monday through Friday from 9:00 AM to 5:00 PM. All clinics are closed on Saturdays, Sundays, and public holidays. Standard appointment slots are scheduled in 30-minute intervals between 9:00 AM and 5:00 PM on weekdays.</p>',
    '<p>Patients may reschedule an upcoming appointment to any available weekday slot (Monday-Friday, 9:00 AM to 5:00 PM) within the next 30 days at no charge. If you need to reschedule or cancel within 24 hours of your scheduled appointment time, a $25 late-change fee may apply unless waived for urgent circumstances. Appointments cannot be booked more than 30 days in advance through the virtual assistant.</p>',
    '<p>Please arrive 15 minutes prior to your scheduled appointment time to complete check-in. Bring a valid government-issued photo ID, your current insurance card, and a list of any current medications or allergies. If you are a new patient, please complete your digital intake form at least 2 hours before arrival.</p>'
};

List<SObject> draftsToInsert = new List<SObject>();
for (Integer i = 0; i < titles.size(); i++) {
    SObject art = kavType.newSObject();
    art.put('Title', titles[i]);
    art.put('UrlName', urlNames[i]);
    if (fieldMap.containsKey('summary') && fieldMap.get('summary').getDescribe().isCreateable()) {
        art.put('Summary', summaries[i]);
    }
    if (bodyFieldApiName != null) {
        art.put(bodyFieldApiName, bodies[i]);
    }
    draftsToInsert.add(art);
}

insert draftsToInsert;

Set<Id> draftIds = new Set<Id>();
for (SObject d : draftsToInsert) {
    draftIds.add(d.Id);
}

List<SObject> insertedDrafts = Database.query('SELECT Id, Title, KnowledgeArticleId FROM Knowledge__kav WHERE Id IN :draftIds');
for (SObject draft : insertedDrafts) {
    Id kaId = (Id) draft.get('KnowledgeArticleId');
    KbManagement.PublishingService.publishArticle(kaId, true);
    System.debug('Published Knowledge Article: ' + draft.get('Title') + ' (KnowledgeArticleId: ' + kaId + ')');
}
