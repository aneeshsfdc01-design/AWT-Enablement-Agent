/**
 * Searches published Ascend Clinics Knowledge__kav articles directly so policy answers
 * are always grounded in real-time Salesforce Knowledge without Data Cloud index lag.
 */
public with sharing class AscendSearchKnowledgeAction {

    private static final String STATUS_ONLINE = 'Online';
    private static final String DEFAULT_LANGUAGE = 'en_US';
    private static final Integer MAX_ARTICLES = 25;

    /**
     * Input query passed from Agentforce.
     */
    public class Request {
        @InvocableVariable(label='Search Text' description='Policy, clinic hours, or visit preparation question from the user' required=true)
        public String searchText;
    }

    /**
     * Grounded Knowledge article results returned to Agentforce.
     */
    public class Response {
        @InvocableVariable(label='Is Success' description='True when Knowledge query completed without error')
        public Boolean isSuccess;

        @InvocableVariable(label='Article Count' description='Number of published Knowledge articles returned')
        public Integer articleCount;

        @InvocableVariable(label='Knowledge Content' description='Formatted titles, summaries, and full text of published Ascend Clinics Knowledge articles')
        public String knowledgeContent;

        @InvocableVariable(label='Error Message' description='Technical error message if query failed')
        public String errorMessage;

        @InvocableVariable(label='Error Type' description='Exception type name if query failed')
        public String errorType;
    }

    /**
     * Retrieves published Ascend Clinics Knowledge articles dynamically across all readable text fields.
     * @param requests List of Knowledge search requests
     * @return List of Response records matching request order
     */
    @InvocableMethod(
        label='Search Ascend Clinics Knowledge'
        description='Retrieves published Ascend Clinics Knowledge articles covering clinic hours, rescheduling/cancellation policies, and visit preparation.'
        category='Ascend Clinics'
    )
    public static List<Response> searchKnowledge(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }

        try {
            List<String> queryFields = getReadableKnowledgeFields();
            String soql = 'SELECT ' + String.join(queryFields, ', ') +
                ' FROM Knowledge__kav' +
                ' WHERE PublishStatus = :STATUS_ONLINE AND Language = :DEFAULT_LANGUAGE' +
                ' WITH USER_MODE' +
                ' ORDER BY Title ASC' +
                ' LIMIT ' + MAX_ARTICLES;

            List<SObject> articles = Database.query(soql);
            String formattedKnowledge = formatArticles(articles, queryFields);

            for (Request req : requests) {
                Response res = new Response();
                res.isSuccess = true;
                res.articleCount = articles.size();
                res.knowledgeContent = formattedKnowledge;
                responses.add(res);
            }
        } catch (Exception ex) {
            for (Request req : requests) {
                Response res = new Response();
                res.isSuccess = false;
                res.articleCount = 0;
                res.knowledgeContent = '';
                res.errorMessage = ex.getMessage();
                res.errorType = ex.getTypeName();
                responses.add(res);
            }
        }

        return responses;
    }

    private static List<String> getReadableKnowledgeFields() {
        List<String> fields = new List<String>{ 'Id', 'Title', 'Summary' };
        Map<String, Schema.SObjectField> fieldMap = Schema.SObjectType.Knowledge__kav.fields.getMap();
        Set<String> excludedStandard = new Set<String>{
            'id', 'title', 'summary', 'urlname', 'language', 'publishstatus',
            'knowledgearticleid', 'articlecasenumber', 'articlenumber'
        };

        for (String fieldName : fieldMap.keySet()) {
            Schema.DescribeFieldResult dfr = fieldMap.get(fieldName).getDescribe();
            Schema.DisplayType fieldType = dfr.getType();
            if (
                dfr.isAccessible() &&
                !excludedStandard.contains(fieldName.toLowerCase()) &&
                (fieldType == Schema.DisplayType.TEXTAREA || fieldType == Schema.DisplayType.STRING) &&
                (fieldName.endsWithIgnoreCase('__c') || fieldName.equalsIgnoreCase('Answer') || fieldName.equalsIgnoreCase('Details') || fieldName.equalsIgnoreCase('Content'))
            ) {
                fields.add(dfr.getName());
            }
        }
        return fields;
    }

    private static String formatArticles(List<SObject> articles, List<String> queryFields) {
        if (articles.isEmpty()) {
            return 'No published Knowledge articles were found.';
        }

        List<String> blocks = new List<String>();
        for (SObject art : articles) {
            List<String> lines = new List<String>();
            lines.add('### ' + String.valueOf(art.get('Title')));

            String summary = (String) art.get('Summary');
            if (String.isNotBlank(summary)) {
                lines.add('Summary: ' + summary.stripHtmlTags().trim());
            }

            for (String f : queryFields) {
                if (f == 'Id' || f == 'Title' || f == 'Summary') {
                    continue;
                }
                Object rawVal = art.get(f);
                if (rawVal != null && String.isNotBlank(String.valueOf(rawVal))) {
                    lines.add(String.valueOf(rawVal).stripHtmlTags().trim());
                }
            }
            blocks.add(String.join(lines, '\n'));
        }
        return String.join(blocks, '\n\n---\n\n');
    }
}
